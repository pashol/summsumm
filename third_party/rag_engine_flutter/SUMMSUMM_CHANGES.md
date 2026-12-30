Copy of rag_engine_flutter 0.17.0 (MIT, see LICENSE) with one change in
`rust/src/api/tokenizer.rs`: truncation no longer clones the whole tokenizer.
With the 250k-token vocabulary of multilingual-e5-small that clone took about
0.5 s per text chunk on a phone.
