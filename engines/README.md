# TTS 上游引擎源码（engines/）

本目录是随 TTS-LF 仓库分发的第三方 TTS 引擎源码副本，**版权归各上游作者所有，按各自许可证分发**（许可证原文见仓库根 `LICENSES/`）。TTS-LF 只做语言适配与 LingoFuse 接入，不修改上游核心算法；`MeloTTS` 仅应用了本仓库的 3 文件懒加载补丁。

- **`chatterbox/`** — 上游：resemble-ai/chatterbox；固定提交 `ab55923c27757c90cfcc407baa57dc25a7d25217`；许可：MIT；构建验证状态：Python 语法编译通过，GPU 推理待实测。
- **`CosyVoice/`** — 上游：FunAudioLLM/CosyVoice；固定提交 `06becc8476ae40d1cb9afe8143e7311e650a301c`；许可：Apache-2.0；构建验证状态：Python 语法编译通过，GPU 推理待实测。
- **`GPT-SoVITS/`** — 上游：bilibili/GPT-SoVITS；固定提交 `6d51ffceafbf240145619af4c92408a6e54b7924`；许可：MIT；构建验证状态：Python 语法编译通过，GPU 推理待实测。
- **`MeloTTS/`** — 上游：myshell-ai/MeloTTS；固定提交 `209145371cff8fc3bd60d7be902ea69cbdb7965a` 并应用本仓库补丁；许可：MIT；构建验证状态：语法编译通过，GPU 环境（CUDA） NVIDIA GPU CUDA 推理实测通过。
- **`Spark-TTS/`** — 上游：SparkAudio/Spark-TTS；固定提交 `2f1ea9082400547242641f5271b6f941c9f439d1`；许可：代码 Apache-2.0；构建验证状态：Python 语法编译通过，GPU 推理待实测。
- **`VoxCPM/`** — 上游：OpenBMB/VoxCPM；固定提交 `300e4260b509066151d623dc9c0aa922cf82232b`；许可：Apache-2.0；构建验证状态：Python 语法编译通过，GPU 推理待实测。

说明：

- 源码副本来自本地构建工作区（`<tts-workspace>\repos`，即 `<share>\BuildWorkspace`）中已通过语法编译检查的 checkout，去掉了 `.git` 元数据，保留完整目录结构、演示素材与各子目录自带的 LICENSE。
- 第三方目录内的 Markdown 文档保持上游原样（其中可能包含上游自己的宽表格），不适用本仓库自有文档的排版规范。
- `index-tts/index-tts` 尚未取得可用源码，暂不在本目录；`Indextts2` 的主模型、`hf_cache/` 4 个辅助文件与 `w2v-bert-2.0` 已发布到自有 ModelScope 仓库并列入模型清单，引擎 worker 与环境接入待完成。
- 推理所需的 Python 模型权重不随仓库分发，请用 `scripts/download_models.py` 获取；权重许可见 `docs/MODEL_DEPLOYMENT.md`（`spark-tts` 权重为仅非商业的 CC-BY-NC-SA-4.0，`indextts2` 权重为《bilibili 模型使用许可协议》）。
- 这些源码不参与 TTS-LF 服务端入口直接导入；服务通过 `config/service.json` 的 `repo_dir` 与各引擎适配器调用，默认已启用的 MeloTTS 可用 `scripts/setup_engines.py` 或本目录 `engines/MeloTTS` 准备。