Copy of rag_engine_flutter 0.17.0 (MIT, see LICENSE) with these changes:

- `rust/src/api/tokenizer.rs`: truncation no longer clones the whole tokenizer.
  With the 250k-token vocabulary of multilingual-e5-small that clone took about
  0.5 s per text chunk on a phone.
- `cargokit/gradle/plugin.gradle`: debug builds no longer add x86 and x86_64.
  The app excludes those from the APK, so they only cost build time and several
  GB of disk.
