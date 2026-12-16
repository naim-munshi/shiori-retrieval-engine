"""Development-only conversion. Run on macOS; no model download at app runtime."""
import argparse
import pathlib
import re
import json
import torch
import coremltools as ct
from sentence_transformers import SentenceTransformer
import numpy as np

MODEL = "sentence-transformers/distiluse-base-multilingual-cased-v2"

class Encoder(torch.nn.Module):
    def __init__(self, source):
        super().__init__()
        self.encoder = source[0].auto_model
        self.projection = source[2].linear
        self.activation = source[2].activation_function
    def forward(self, input_ids, attention_mask):
        hidden = self.encoder(input_ids=input_ids, attention_mask=attention_mask, return_dict=False)[0]
        mask = attention_mask.unsqueeze(-1).to(hidden.dtype)
        pooled = (hidden * mask).sum(1) / mask.sum(1).clamp(min=1)
        return torch.nn.functional.normalize(self.activation(self.projection(pooled)), p=2, dim=1)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--revision", required=True)
    parser.add_argument("--out", type=pathlib.Path, required=True)
    args = parser.parse_args()
    if not re.fullmatch(r"[0-9a-f]{40}", args.revision):
        parser.error("Require an exact commit revision, not main")
    args.out.mkdir(parents=True, exist_ok=True)
    source = SentenceTransformer(MODEL, revision=args.revision, device="cpu").eval()
    model = Encoder(source).eval()
    tokenizer = source.tokenizer
    texts = ["Private document retrieval.", "日本語の文書検索", "A café in 東京。", "a " * 200]
    inputs = tokenizer(texts, padding="max_length", truncation=True, max_length=128, return_tensors="pt")
    with torch.no_grad():
        ref = source.encode(texts, normalize_embeddings=True, convert_to_numpy=True)
        actual = model(inputs["input_ids"],inputs["attention_mask"]).numpy()
        np.testing.assert_allclose(actual,ref,atol=2e-5,rtol=2e-4)
        traced = torch.jit.trace(model,(inputs["input_ids"][:1].int(),inputs["attention_mask"][:1].int()))
    converted = ct.convert(traced,convert_to="mlprogram",inputs=[
        ct.TensorType(name="input_ids",shape=(1,128),dtype=np.int32),
        ct.TensorType(name="attention_mask",shape=(1,128),dtype=np.int32)],
        outputs=[ct.TensorType(name="embedding",dtype=np.float32)],
        minimum_deployment_target=ct.target.iOS17,compute_precision=ct.precision.FLOAT16)
    converted.save(str(args.out/"EncoderFP16.mlpackage"))
    config = ct.optimize.coreml.OptimizationConfig(global_config=ct.optimize.coreml.OpLinearQuantizerConfig(mode="linear_symmetric",dtype="int8"))
    compressed = ct.optimize.coreml.linear_quantize_weights(converted,config=config)
    compressed.save(str(args.out/"EncoderINT8.mlpackage"))
    tokenizer.save_pretrained(str(args.out))
    fixtures = [{"text":t,"ids":i.tolist(),"mask":m.tolist(),"embedding":e.tolist()} for t,i,m,e in zip(texts,inputs["input_ids"],inputs["attention_mask"],ref)]
    (args.out/"parity.json").write_text(json.dumps({"model":MODEL,"revision":args.revision,"cases":fixtures},ensure_ascii=False),encoding="utf-8")
    print("Assets exported; Core ML prediction parity and device profiling still required.")

if __name__ == "__main__":
    main()
