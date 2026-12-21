# TTS-LF 编译与运行指南

本文档面向第一次在本机落地 TTS-LF 的开发者，覆盖：运行环境、LingoFuse 运行时获取、七个已实测 Python 引擎的虚拟环境与依赖、模型下载、服务自检、Pascal（FPC / Delphi 兼容）编译与 Demo 运行。文中实测版本均来自 2026-12-21 / 2026-12-22 作者机器（Windows 11 x64，TestHost-5 + 独立 NVIDIA GPU，本地运行根目录 `<tts-workspace>`）。

## 1. 前置条件

- 操作系统：Windows x64（Windows 10 / 11 或 Windows Server 同架构；仅在 Windows 11 x64 实测）。
- Git（克隆仓库、拉取 MeloTTS 源码）。
- Python 3.10+：运行 LingoFuse 服务本体 `tts_lf_service.py`（只依赖标准库，实测 3.14.7）与模型下载器 `download_models.py`。
- Python 3.11（64 位）：为 7 个已启用引擎各创建独立虚拟环境（实测 3.11.18）。
- LingoFuse 运行时（4 个原生 DLL：`LingoFuse64.dll`、`z_ipc_64.dll`、`mimalloc64.dll`、`mimalloc-redirect.dll`）。仓库已内置 Python 绑定 `vendor/lingofuse`（MIT，纯 Python 文件），原生 DLL 不入库，需要从 LingoFuse 发行包或本地构建产物复制。
- Pascal 编译器（二选一或都装）：
  - Lazarus 4.8 / FPC 3.2.2（Windows x64 交叉/原生编译器 `fpc.exe`），用于编译并运行命令行 Demo。
  - RAD Studio 37.0（Delphi 13）`dcc32.exe` / `dcc64.exe`，仅用于 Pascal 接口单元的编译兼容验证（不提供 Delphi 运行版 Demo）。
- 磁盘空间：模型清单合计约 27 GB（清单文件字节数合计约 26.6 GiB，另需解压与运行缓冲），七个已实测引擎的独立 Python 3.11 虚拟环境合计约 25–35 GB；建议预留至少 70 GB 可用空间。

## 2. 目录约定

TTS-LF 把源码与数据分开存放。数据根目录代号 `<TTS_LAB_ROOT>`，默认值写在 `config/service.json` 的 `data_root` 字段（作者机器为 `<tts-workspace>`）；也可以用同名环境变量 `TTS_LAB_ROOT` 覆盖，优先级最高。

```text
<repo>\                              仓库目录（任意路径，例如 <repos>\TTS-LF）
├─ tts_lf_service.py                 服务入口
├─ download_models.py                模型下载器根入口（转发 scripts\download_models.py）
├─ config\service.json               服务配置（路径用 ${TTS_LAB_ROOT} 占位）
├─ config\models.json                模型清单（仓库、文件大小、SHA256）
├─ src\ttslf\                        服务实现与 workers 适配器
├─ clients\pascal\                   Pascal 客户端 5 单元 + lingofuse 绑定 + demo
├─ vendor\lingofuse\                 LingoFuse Python 绑定（已入库，MIT）
├─ deploy\                           LingoFuse 原生 DLL（不入库，见第 3 步）
├─ patches\melotts\                  MeloTTS 通用补丁
├─ requirements\                     各引擎虚拟环境的 pip freeze 依赖（含 5 个 GPU 引擎独立清单）
├─ scripts\                          启动、自检、模型下载、引擎源码准备、运行时复制
└─ source-data\                      实测证据（Delphi 编译日志、Demo 结果/日志、LingoFuse 冒烟日志）
```

服务配置里的每个路径都写成 `${TTS_LAB_ROOT}/...`，相对路径（如 `logs`）按仓库根目录解析。配置加载顺序为：`TTS_LAB_ROOT` 环境变量 > `config/service.json` 的 `data_root` > `<repo>/data`。

```text
<TTS_LAB_ROOT>\
├─ envs\sherpa\Scripts\python.exe      Kokoro 引擎虚拟环境（Python 3.11 + sherpa-onnx 2.0.4）
├─ envs\torchbase\Scripts\python.exe   MeloTTS 引擎虚拟环境（Python 3.11 + torch 2.6.0 + transformers 4.27.4）
├─ repos\MeloTTS                       MeloTTS 固定提交源码 + 补丁
├─ models\                             模型目录（13 个目录，见第 5 步与 docs\MODEL_DEPLOYMENT.md）
└─ out\                                合成 WAV 输出目录
```

## 3. 获取代码与 LingoFuse 运行时

```powershell
git clone <TTS-LF 仓库地址> <repos>\TTS-LF
cd <repos>\TTS-LF

# 复制 4 个 LingoFuse 运行时 DLL 到 .\deploy
powershell -ExecutionPolicy Bypass -File scripts\fetch_runtime.ps1 -Source <含 4 个 DLL 的目录>
# 也可以设置环境变量 LF_RUNTIME_DIR，或把 LingoFuse 的 Binary 目录放在仓库同级
```

`vendor/lingofuse` 随仓库提供，不需要额外安装。`deploy` 下 4 个 DLL 只用于本机运行（Pascal Demo 运行目录还需要再复制一份到 exe 同级目录，见第 7 步）。

## 4. 准备 Python 引擎环境

服务本体不需要创建虚拟环境，任意 Python 3.10+ 都可以直接运行 `tts_lf_service.py`。下面两个虚拟环境只给 worker 子进程使用。以下命令假设把 Python 3.11 的启动命令记为 `py -3.11`（也可替换为 `<Python>\python.exe` 等实际路径）。

### 4.1 Kokoro 引擎环境（sherpa-onnx ONNX，C++ 运行时）

```powershell
py -3.11 -m venv <tts-workspace>\envs\sherpa
<tts-workspace>\envs\sherpa\Scripts\python.exe -m pip install --upgrade pip
<tts-workspace>\envs\sherpa\Scripts\python.exe -m pip install -r requirements\engine-kokoro-py311.txt
```

主要依赖（完整 19 项固定版本见 `requirements\engine-kokoro-py311.txt`）：

- `sherpa-onnx==2.0.4`、`sherpa-onnx-core==2.0.4`：离线 TTS 推理（C++ ONNX Runtime 的 Python 绑定，wheel 内置引擎与 espeak-ng 数据）。
- `numpy==2.4.6`、`soundfile==0.14.0`：音频数组与 WAV 读写。
- `modelscope` / `requests` / `tqdm` 等为下载辅助依赖，随 freeze 保留。

验证：

```powershell
<tts-workspace>\envs\sherpa\Scripts\python.exe -c "import sherpa_onnx, numpy, soundfile; print('sherpa-onnx', sherpa_onnx.__version__)"
```

### 4.2 MeloTTS 引擎环境（PyTorch，CPU 推理）

先安装 PyTorch 2.6.0（有 CUDA 12.4 显卡与纯 CPU 两种来源，按机器选择）：

```powershell
py -3.11 -m venv <tts-workspace>\envs\torchbase
<tts-workspace>\envs\torchbase\Scripts\python.exe -m pip install --upgrade pip

# 二选一：
# CUDA 12.4 版本（作者机器实测：torch 2.6.0+cu124，NVIDIA GPU）
<tts-workspace>\envs\torchbase\Scripts\python.exe -m pip install torch==2.6.0 torchaudio==2.6.0 --index-url https://download.pytorch.org/whl/cu124
# 纯 CPU 版本
# <tts-workspace>\envs\torchbase\Scripts\python.exe -m pip install torch==2.6.0 torchaudio==2.6.0 --index-url https://download.pytorch.org/whl/cpu

# 再安装其余 97 个依赖（transformers 4.27.4、tokenizers 0.13.3、librosa 0.9.1 等）
<tts-workspace>\envs\torchbase\Scripts\python.exe -m pip install -r requirements\engine-melotts-py311.txt
```

说明：

- `requirements\engine-melotts-py311.txt` 故意不包含 `torch` / `torchaudio` 两行，避免在不同机器上被 `+cu124` 或 `+cpu` 本地版本号卡住；PyTorch 固定为 2.6.0，`transformers` 固定为 4.27.4，不要随意升级（MeloTTS 依赖旧版 `AutoModelForMaskedLM` 调用方式）。
- MeloTTS 本身**不执行** `pip install .`，而是由 worker 把源码目录加入 `sys.path`；其 `requirements.txt` 里包含日/韩/法/西语 G2P 依赖，在中文场景不需要。

验证：

```powershell
<tts-workspace>\envs\torchbase\Scripts\python.exe -c "import torch, transformers, librosa; print(torch.__version__, transformers.__version__, librosa.__version__)"
```

### 4.3 准备 MeloTTS 源码（固定提交 + 仓库补丁）

```powershell
<Python>\python.exe -X utf8 scripts\setup_engines.py --check
<Python>\python.exe -X utf8 scripts\setup_engines.py
```

脚本会：

1. 克隆 `https://github.com/myshell-ai/MeloTTS.git` 到 `<TTS_LAB_ROOT>\repos\MeloTTS`（可用 `--git-url` 换成镜像），检出固定提交 `209145371cff8fc3bd60d7be902ea69cbdb7965a`。
2. 应用 `patches\melotts\0001-lazy-language-imports.patch`，只改 3 个文件：
   - `melo/text/__init__.py`：`get_bert()` 按语言懒导入 BERT 模块；
   - `melo/text/cleaner.py`：`language_module_map` 懒加载，只导入 ZH / EN / ZH_MIX_EN；
   - `melo/text/english.py`：用本文件内的 `distribute_phone` 替代 `from .japanese import distribute_phone`，去掉对日文 G2P 包的硬依赖。

补丁**不包含任何本机绝对路径**。MeloTTS 上游代码里 BERT 模型名是 HuggingFace id（`bert-base-multilingual-uncased`、`bert-base-uncased`、`hfl/chinese-roberta-wwm-ext-large`），由 `src\ttslf\workers\melotts.py` 的 `_install_offline_bert()` 在 `from melo.api import TTS` 之前对 `AutoTokenizer.from_pretrained` 与 `AutoModelForMaskedLM.from_pretrained` 做名称到本地模型目录的重映射（`bert_map`），完全离线加载，不改上游文件。

### 4.4 其余五个已实测引擎（统一做法）

TTS-LF 当前共有 7 个已实测引擎：`kokoro`、`melotts`、`chatterbox`、`voxcpm2`、`spark-tts`、`gpt-sovits`、`cosyvoice2`。其中 5 个需要 GPU 的 PyTorch 引擎各自使用独立 Python 3.11 虚拟环境，目录约定为 `<TTS_LAB_ROOT>\envs\<engine>\Scripts\python.exe`，上游源码目录约定为 `<TTS_LAB_ROOT>\repos\<repo>`。仓库 `engines\` 目录已随仓保存 6 个上游源码快照（`chatterbox`、`CosyVoice`、`GPT-SoVITS`、`MeloTTS`、`Spark-TTS`、`VoxCPM`），首次部署时复制到数据目录即可：

```powershell
$root = '<tts-workspace>'   # 按本机数据目录修改；服务支持 TTS_LAB_ROOT 覆盖
New-Item -ItemType Directory -Force "$root\repos","$root\envs","$root\models","$root\out","$root\logs" | Out-Null
Copy-Item -Recurse -Force .\engines\* "$root\repos\"
```

五个 GPU 引擎都按 `Python 3.11 + torch 2.6.0+cu124 / torchaudio 2.6.0+cu124` 实测；创建环境先用 PyTorch cu124 索引安装基础包，再按各自 `requirements\engine-<engine>-py311.txt` 安装其余依赖（full freeze 中包含 `torch==2.6.0+cu124` 行，若平台不是 Windows/CUDA 12.4 可先删掉这两行再装 CPU 版本）：

```powershell
# 以 chatterbox 为例；voxcpm2 / spark-tts / gpt-sovits / cosyvoice2 同理替换名称
py -3.11 -m venv "$root\envs\chatterbox"
& "$root\envs\chatterbox\Scripts\python.exe" -m pip install --upgrade pip
& "$root\envs\chatterbox\Scripts\python.exe" -m pip install torch==2.6.0 torchaudio==2.6.0 --index-url https://download.pytorch.org/whl/cu124
& "$root\envs\chatterbox\Scripts\python.exe" -m pip install -r requirements\engine-chatterbox-py311.txt
```

各引擎关键依赖与适配器要点：

- `chatterbox`：环境 `envs\chatterbox`，依赖清单 `requirements\engine-chatterbox-py311.txt`（`transformers==5.2.0`、`diffusers==0.29.0`、`librosa==0.11.0`、`conformer==0.3.2`、`s3tokenizer`、`resemble-perth` 等）；适配器 `workers\chatterbox.py` 从 `repo_dir\src` 导入 `chatterbox`，直接读取模型目录 V3 权重 `ve.safetensors / t3_mtl23ls_v3.safetensors / s3gen_v3.safetensors / conds.pt / Cangjie5_TC.json / grapheme_mtl_merged_expanded_v1.json`，不触发 HuggingFace 联网。
- `voxcpm2`：环境 `envs\voxcpm`，依赖清单 `requirements\engine-voxcpm2-py311.txt`（`transformers==4.51.3`、`tokenizers==0.21.4`、`einops`、`librosa`、`numpy==1.26.4` 等）；适配器 `workers\voxcpm.py` 从 `repo_dir\src` 导入 `voxcpm`，加载 `models\voxcpm2`，输出 48 kHz。
- `spark-tts`：环境 `envs\sparktts`，依赖清单 `requirements\engine-spark-tts-py311.txt`（`transformers==4.46.2`、`tokenizers==0.20.3`、`numpy==2.2.3`、`einops`、`omegaconf`、`soxr` 等）；适配器 `workers\sparktts.py` 从 `repo_dir` 导入 `SparkTTS`，加载 `models\spark-tts`（LLM + BiCodec + wav2vec2），输出 16 kHz。
- `gpt-sovits`：环境 `envs\gptsovits`，依赖清单 `requirements\engine-gpt-sovits-py311.txt`（`transformers==4.51.3`、`tokenizers==0.21.4`、`librosa==0.10.2`、`funasr`、`pyopenjtalk`、`g2p_en`、`jieba_fast`、`split-lang`、`fast_langdetect`、`x_transformers`、`onnxruntime` 等）；适配器 `workers\gptsovits.py` 使用上游 `TTS_Config/TTS`，读取 `models\gpt-sovits\gsv-v2final-pretrained`、`chinese-hubert-base`、`chinese-roberta-wwm-ext-large`，并默认用 `repos\CosyVoice\asset\zero_shot_prompt.wav` 作为参考音频。中文 G2PW 拼音模型目录 `GPT_SoVITS\text\G2PWModel` 需位于上游 repo 内（随模型资源准备，不随 Git 提交）。
- `cosyvoice2`：环境 `envs\cosyvoice`，依赖清单 `requirements\engine-cosyvoice2-py311.txt`（`transformers==4.51.3`、`tokenizers==0.21.4`、`diffusers==0.29.0`、`conformer`、`HyperPyYAML`、`hydra-core`、`lightning==2.2.4`、`onnxruntime==1.18.0`、`onnx==1.16.0`、`librosa==0.10.2`、`wetext==0.0.4`、`pyworld`、`matplotlib`、`pyarrow==18.1.0` 等）；适配器 `workers\cosyvoice2.py` 同时把 `repo_dir\third_party\Matcha-TTS` 与 `repo_dir` 加入 `sys.path`，调用 `cosyvoice.cli.cosyvoice.AutoModel` 加载 `models\cosyvoice2`，中文走零样本克隆，其他语言走跨语种克隆。

快速验证五个 GPU 引擎（先确保 `deploy\` 有 LingoFuse DLL，模型已按第 5 节准备好）：

```powershell
$env:TTS_LAB_ROOT = '<tts-workspace>'
foreach ($e in 'chatterbox','voxcpm2','spark-tts','gpt-sovits','cosyvoice2') {
  <Python>\python.exe -X utf8 tts_lf_service.py --selftest --engine $e --text "你好，这是 TTS-LF 多引擎自检。"
}
```

## 5. 下载模型

模型权重不进入 Git 仓库。`config\models.json` 记录了 11 组模型（10 个目录 + 1 个 tar.bz2 发行包）的上游仓库、每个文件的字节数与 SHA256。

```powershell
# 1) 先看本地是否齐全（不下载）
<Python>\python.exe -X utf8 download_models.py --check

# 2) 只检查已启用引擎必需的模型（kokoro、melotts-zh、两个 BERT、gpt-sovits 里的 chinese-roberta）
<Python>\python.exe -X utf8 download_models.py --check --hash --model kokoro,melotts-zh,bert-base-multilingual-uncased,bert-base-uncased,gpt-sovits

# 3) 下载全部缺失文件（默认走自有 ModelScope 每引擎独立仓库，见 config/models.json；支持 .part 断点续传）
<Python>\python.exe -X utf8 download_models.py
<Python>\python.exe -X utf8 download_models.py --model kokoro --source upstream
<Python>\python.exe -X utf8 download_models.py --model kokoro --source hf
<Python>\python.exe -X utf8 download_models.py --dest <tts-workspace> --check
```

参数：`--check` 只校验；`--hash` 额外核对 SHA256（全量约 3–4 分钟）；`--model` 可重复或用逗号分隔；`--source modelscope|upstream|hf` 选择来源（默认 `modelscope` = 各模型对应的自有独立仓库，如 `tts-lf-kokoro`、`tts-lf-melotts`；`upstream` = 各模型原始 ModelScope 上游仓库；`hf` 走 `hf-mirror.com`，小元数据文件如 `tokenizer_config.json` 排版不同会给出警告并保留，大权重文件哈希不符会删除并报错；也可用环境变量 `TTS_MODEL_SOURCE` 指定）；`--dest` 指定数据根目录；`--force` 强制重下；`--retries` 重试次数。

模型清单、上游仓库 ID、许可证与注意事项见 `docs\MODEL_DEPLOYMENT.md`。下载脚本已在作者机器实测：`melotts-zh`、`kokoro` 早先从合集仓 `PassByYou888/tts-lf-models` 下载 + SHA256 校验通过；拆分到每引擎独立仓后已用公开 API 逐文件核对 11/11 组模型路径与大小；上游 ModelScope 与 hf-mirror 路径亦验证通过；本地全部 11 组模型 `--check` 通过。

## 6. 启动服务并自检

```powershell
# 查看配置解析结果（含 data_root、引擎表）
<Python>\python.exe -X utf8 tts_lf_service.py --info
<Python>\python.exe -X utf8 tts_lf_service.py --engines

# 进程内自检（会拉起对应 worker 子进程，不需要先启动常驻服务）
<Python>\python.exe -X utf8 tts_lf_service.py --selftest --engine kokoro --text "你好，世界"
<Python>\python.exe -X utf8 tts_lf_service.py --selftest --engine melotts --text "你好，世界"

# 后台启动常驻服务（App "TTS"，端点 ipc:tts），日志写入 logs\service_stdout.log / service_stderr.log
powershell -ExecutionPolicy Bypass -File scripts\start_service.ps1

# Python LingoFuse 客户端冒烟（info / list_engines / list_voices / synthesize / bye）
<Python>\python.exe -X utf8 tests\lf_client_smoke.py ipc:tts kokoro
```

预期：自检输出 JSON 中 `"ok": true`，`audio_path` 指向 `<TTS_LAB_ROOT>\out\tts_<engine>_<时间>_001.wav`；Kokoro 首次冷启动约 5 秒（RTF≈0.30），MeloTTS 首次冷启动约 13–20 秒（CPU RTF≈1.8）。停止常驻服务可用 `tts.shutdown`（`tests\lf_client_smoke.py` 默认只调用 `tts.bye`，不会关闭服务）。

## 7. Pascal 客户端编译与运行

### 7.1 FPC 3.2.2（已运行验证，L1）

被测工程位于作者机器 `<demos>\TTSPascal_Demo`，其 `Common` 目录是 `clients\pascal\` 8 个 Pascal 单元（6 个 TTS 接口单元 + lingofuse_import/helper）的副本，`_1500_TTS_CLI\tts_demo_cli.lpr` 与仓库 `clients\pascal\demo\tts_demo_cli.lpr` 相同。在仓库内直接编译的做法：

```powershell
# 准备输出目录与 DCU 临时目录
New-Item -ItemType Directory -Force -Path .\Temp\dcu, .\Binary | Out-Null

# -Fu 依次：clients\pascal、LingoFuse 的 Pascal 绑定目录（即 <lingofuse-root>\pascal 的挂载点，例如 <workspace>\rootlink\LingoFuse\pascal）
& '<Lazarus>\fpc\3.2.2\bin\x86_64-win64\fpc.exe' -Mdelphi `
  -Fu"<repos>\TTS-LF\clients\pascal" `
  -Fu'<workspace>\rootlink' `
  -Fu'<workspace>\rootlink\LingoFuse\pascal' `
  -FU"<repos>\TTS-LF\Temp\dcu" `
  -o"<repos>\TTS-LF\Binary\tts_demo_cli.exe" `
  clients\pascal\demo\tts_demo_cli.lpr
```

- 作者机器实测命令（图形 Demo 工程）：
  `cd <demos>\TTSPascal_Demo\_1500_TTS_CLI; & '<Lazarus>\fpc\3.2.2\bin\x86_64-win64\fpc.exe' -Mdelphi -Fu'<demos>\TTSPascal_Demo\Common' -Fu'<workspace>\rootlink' -Fu'<workspace>\rootlink\LingoFuse\pascal' -FU'<demos>\TTSPascal_Demo\Temp\dcu\_1500_TTS_CLI' -o'<demos>\TTSPascal_Demo\Binary\_1500_TTS_CLI.exe' tts_demo_cli.lpr`
- 运行前把 `deploy\` 下 4 个 DLL 复制到 exe 同级目录，并设置环境变量：
  - `TTS_LF_ROOT`：TTS-LF 服务脚本目录（**优先级最高**：`TTS_LF_ROOT` → exe 向上 4 级 → 开发树 `<repos>\TTS-LF`；实测指向 `<tts-workspace>\app` 时自动拉起 本地服务并输出到 `<tts-workspace>\out\`）。
  - `TTS_LF_PYTHON`：服务端 Python（默认 `<Python>\python.exe`）。
- 运行全量自检（自动拉起服务 → 11 项检查 → 停止服务）：

```powershell
.\Binary\tts_demo_cli.exe --auto
# 单次合成
.\Binary\tts_demo_cli.exe --synth --engine=kokoro --text="你好，世界"
```

预期：`--auto` 约 50–80 秒，11/11 PASS（service_ready、client_connect、info、list_engines、list_voices_kokoro、synth_kokoro、synth_melotts、error_unknown_engine、error_empty_text、workers_ready、service_stopped），并生成 `_1500_TTS_CLI_result.json`、`_1500_TTS_CLI_run.log`。仓库 `source-data\demo\` 保存了最近一次 11/11 PASS 的结果 JSON 与运行日志。

### 7.2 Delphi 37.0（编译兼容验证，L2）

仓库提供最小冒烟工程 `clients\pascal\demo\TTSDelphiCompileTest.dpr`（`uses System.SysUtils, TTS.Types, TTS.Json, TTS.Protocol, TTS.Client, TTS.Service.Manager, TTS.Facade`）。在 RAD Studio 37.0 命令行环境（`rsvars.bat`）下执行：

```bat
call "<ProgramFiles>\Embarcadero\Studio\37.0\bin\rsvars.bat"
set "BDSLIB=<ProgramFiles>\Embarcadero\Studio\37.0\lib"
cd /d <工作目录>\delphi_compile

dcc32.exe -B -Q -NSSystem ^
  -U"%BDSLIB%\win32\release;%BDSLIB%\win32\debug;<repos>\TTS-LF\clients\pascal;<workspace>\rootlink;<workspace>\rootlink\LingoFuse\pascal" ^
  -I"<repos>\TTS-LF\clients\pascal;<workspace>\rootlink;<workspace>\rootlink\LingoFuse\pascal" ^
  -NU".\dcu32" -E"." TTSDelphiCompileTest.dpr > dcc32.log 2>&1

dcc64.exe -B -Q -NSSystem ^
  -U"%BDSLIB%\win64\release;%BDSLIB%\win64\debug;<repos>\TTS-LF\clients\pascal;<workspace>\rootlink;<workspace>\rootlink\LingoFuse\pascal" ^
  -I"<repos>\TTS-LF\clients\pascal;<workspace>\rootlink;<workspace>\rootlink\LingoFuse\pascal" ^
  -NU".\dcu64" -E"." TTSDelphiCompileTest.dpr > dcc64.log 2>&1
```

作者机器实测（2026-12-22，更新 TTS.Facade 后复编）：`dcc32` 与 `dcc64` 均 exit 0，日志无 Error/Fatal（仅 Warning/Hint），覆盖 6 个 TTS 接口单元（含 `TTS.Facade.pas`）。完整日志见 `source-data\delphi_compile\dcc32.log` 与 `dcc64.log`。

注意：这里只声明“Delphi 37.0 Win32 / Win64 编译兼容（L2）”，不声明 Delphi 运行期验证；Delphi 运行 Demo 未提供，Pascal 运行验收以 FPC 3.2.2 为准。若直接运行 `dcc32` 报 `F2613 Unit 'SysUtils' not found`，说明没有先 `call rsvars.bat` 或未设置 `BDSLIB` / `-NS` 命名空间参数。

### 7.3 LCL 图形 Demo（Windows x64 + Lazarus 4.8 / FPC 3.2.2，已运行验证）

仓库 `demos\pascal\` 提供两个面向应用层用户的图形 Demo，界面正文使用 12pt 及以上字号，真实运行截图见仓库 `demos\screenshots\` 与 `README.md` §10。

- **`_1501_TTS_LF_Studio`（TTS-LF 语音工坊）** — 用途：单段文本合成、7 引擎切换、音色/语速调整、真实 WAV 波形与时长/采样率/RTF 指标预览、试听与打开输出目录。点击路径：打开程序 → 在「输入文案」输入文字 → 点击「选择引擎」卡片（如 Kokoro）→ 点击「音色」选择 → 拖动「语速」→ 点击「开始合成」→ 点击右侧「试听这段语音」（或左下「试听」）→ 点击「打开输出目录」。截图：`demos/screenshots/1501_tts_lf_studio.jpg`。
- **`_1502_TTS_LF_Dubbing`（有声剧场 · 多角色配音工坊）** — 用途：多角色对白分段合成、时间轴与总时长/平均 RTF 统计、单段试听与整段顺播。点击路径：打开程序 → 在左侧三张角色卡文本框修改台词 → 点击「重新合成全剧」→ 点击角色卡右侧播放按钮或右侧「成片片段」行试听单段 → 点击「播放全剧」→ 点击「打开输出目录」。截图：`demos/screenshots/1502_tts_lf_dubbing.jpg`。

**公共依赖与编译：**

- 需要 Lazarus 4.8 / FPC 3.2.2（`<Lazarus>\lazbuild.exe`），并把 4 个 LingoFuse DLL 复制到 exe 同级目录；模型、引擎 venv 与 `TTS_LAB_ROOT` 按本文 §4–§5 准备。
- LPI 的搜索路径已写入 `..\..\..\clients\pascal;..\Common;<workspace>\rootlink;<workspace>\rootlink\LingoFuse\pascal`，输出目录为 `..\Binary\`（作者机器对应 `<demos>\TTSPascal_Demo\Binary\`）。
- 作者机器实测编译（工程副本在 `<demos>\TTSPascal_Demo`）：

```powershell
& '<Lazarus>\lazbuild.exe' '<demos>\TTSPascal_Demo\_1501_TTS_LF_Studio\_1501_TTS_LF_Studio.lpi'
& '<Lazarus>\lazbuild.exe' '<demos>\TTSPascal_Demo\_1502_TTS_LF_Dubbing\_1502_TTS_LF_Dubbing.lpi'
```

**运行与自动截图：**

```powershell
# 推荐先把 TTS_LF_ROOT 指向服务目录（本地部署时为 <tts-workspace>\app），并确保 4 个 DLL 在 exe 同级
$env:TTS_LF_ROOT = '<tts-workspace>\app'
$env:TTS_LF_PYTHON = '<Python>\python.exe'

# 交互模式：直接双击 exe；自动模式：真实合成、截屏、写结果 JSON/日志并以 exit code 0 退出
.\Binary\_1501_TTS_LF_Studio.exe --auto --endpoint=ipc:tts_lf --shot=.\Binary\1501_studio.png
.\Binary\_1502_TTS_LF_Dubbing.exe --auto --endpoint=ipc:tts_lf --shot=.\Binary\1502_dubbing.png
```

- 两个 Demo 都内置 `TTTSServiceManager`/`TTTSClient`：可附着已启动的 LingoFuse 服务，也可在 `TTS_LF_ROOT` 指向正确目录时由 Demo 自动拉起服务；`1501` 的自动模式结束时会请求关闭由它连接的服务，便于无人值守测试。
- 自动模式在 exe 同目录生成 `_1501_TTS_LF_Studio_result.json` / `_1501_TTS_LF_Studio_run.log` 与 `_1502_TTS_LF_Dubbing_result.json` / `_1502_TTS_LF_Dubbing_run.log`；截图由 `PrintWindow(PW_RENDERFULLCONTENT)` 抓取，1280×840，不含鼠标指针，统一转 JPG（质量 50）入库。
- 2026-12-22 实测（真实本地服务 `<tts-workspace>\app` + 端点 `ipc:tts_lf`）：`_1501_TTS_LF_Studio.exe` exit 0，Kokoro 中文默认音色 #3，4.21 s @24 kHz，synth 1.365 s，RTF 0.324，真实波形 62 根包络；`_1502_TTS_LF_Dubbing.exe` exit 0，3/3 角色分段成功（Kokoro ×2 + MeloTTS），总时长 11.35 s，平均 RTF 1.515。证据归档在 `source-data\demo\`。

## 8. 其它脚本与行为说明

- `scripts\download_models.py`：见第 5 步。
- `scripts\setup_engines.py`：准备 MeloTTS 源码，见 4.3。
- `scripts\fetch_runtime.ps1`：复制 LingoFuse DLL，见第 3 步。
- `scripts\start_service.ps1`：后台启动服务，可用 `-Python`、`-Endpoint`、`-Foreground`。
- `scripts\run_selftest.ps1 -Engine kokoro|melotts`：进程内自检封装。
- 客户端调用 `tts.shutdown` 后，Python 侧按已知退出路径执行 `tts.bye` → LingoFuse `C4.full_cleanup` → `os._exit`，避免进程残留；常规客户端请优先调用 `tts.bye`，只在需要停掉服务时调用 `tts.shutdown`。

## 9. 常见问题

- **`tts.synthesize` 返回 `MODEL_MISSING`**：模型目录不齐或 `TTS_LAB_ROOT` 指向了别的目录。运行 `download_models.py --check` 查看缺失项。
- **`tts.synthesize` 返回 `ENGINE_NOT_READY` 或 `MODEL_LOAD_FAILED`**：对应引擎 venv 解释器不存在或依赖缺失。检查 `config/service.json` 中该引擎的 `python` 路径，并按第 4 步重装依赖。查看 `logs\worker_<engine>.log`。
- **MeloTTS 启动报 `ModuleNotFoundError: pyopenjtalk` / `cutlet` 等**：MeloTTS 源码没有打补丁或不是固定提交。执行 `python scripts\setup_engines.py` 后确认输出“补丁已应用”。
- **MeloTTS 启动时尝试访问 huggingface.co 加载 BERT**：检查 `src\ttslf\workers\melotts.py` 的 `_install_offline_bert()` 是否生效（init 返回的 `bert_map` 应列出 3 个本地目录），并确认 `<TTS_LAB_ROOT>\models\bert-base-uncased`、`bert-base-multilingual-uncased`、`gpt-sovits\chinese-roberta-wwm-ext-large` 存在。
- **`download_models.py --check` 报 SHA256 不一致**：删除对应文件后重新运行下载（脚本会自动重下）。不要手工修改权重文件。
- **Pascal Demo 报连不上 `ipc:tts`**：先确认 `logs\service_stderr.log` 无报错；检查 `TTS_LF_ROOT`、`TTS_LF_PYTHON` 是否指向本机路径；确认 `Binary` 目录下有 4 个 LingoFuse DLL。
- **服务退出后进程残留**：使用 `tests\lf_client_smoke.py` 或 Pascal 客户端的 `Shutdown`；Python 端正常路径会 `os._exit`。必要时用任务管理器结束残留 `python.exe`。
- **MeloTTS 在 GPU 上反而更慢**：作者在 NVIDIA GPU 上实测 RTF 3.12（CPU 为 1.76），因此 `config/service.json` 默认 `device: cpu`。如需 GPU 可自行改为 `cuda` 并实测。


## 10. 已实测基线（2026-12-21 / 2026-12-22，TestHost-5：Windows 11 x64 + 独立 NVIDIA GPU）

- **服务端 Python**：3.14.7，`tts_lf_service.py --selftest` 的 7 个已启用引擎全部 `ok: true`
- **Kokoro**：12 字中文 → 2.505 s @24 kHz，synth 0.709 s，RTF 0.283（本地部署配置复测：3.775 s @24 kHz，synth 1.118 s，RTF 0.296）
- **MeloTTS**：19 字中文 → 3.804 s @44.1 kHz，synth 7.226 s，RTF 1.9（干净上游 + 通用补丁 + `bert_map`）；本地部署配置复测 3.707 s @44.1 kHz，synth 17.626 s，RTF 4.755
- **Chatterbox**：GPU CUDA 实测 `ok: true`，24 kHz，3.12 s，synth 27.87 s，RTF 8.933
- **VoxCPM2**：GPU CUDA 实测 `ok: true`，48 kHz，5.44 s，synth 38.505 s，RTF 7.078
- **Spark-TTS**：GPU CUDA 实测 `ok: true`，16 kHz，5.68 s，synth 19.6 s，RTF 3.451
- **GPT-SoVITS v2**：GPU CUDA 实测 `ok: true`，32 kHz，5.14 s，synth 21.166 s，RTF 4.118（含冷启动 wall 95.1 s）
- **CosyVoice2**：GPU CUDA 实测 `ok: true`，24 kHz，3.24 s，synth 7.904 s，RTF 2.440（含冷启动 wall 85.3 s）
- **Python 客户端冒烟**：`tests\lf_client_smoke.py ipc:tts <engine>` 逐个引擎对 本地目录常驻服务测试 7/7 PASS；证据归档在 `source-data\lingofuse_smoke\`（含 `SMOKE_SUMMARY.txt` 与 `lf_smoke_<engine>.log`）
- **Pascal 自检**：`_1500_TTS_CLI.exe --auto` 通过 `TTS_LF_ROOT=<tts-workspace>\app` 自动拉起 本地服务，11/11 PASS，exit 0（Kokoro 与 MeloTTS 合成输出到 `<tts-workspace>\out\`）
- **Pascal LCL 图形 Demo**：`_1501_TTS_LF_Studio` exit 0（Kokoro 4.21 s @24 kHz，RTF 0.324，真实波形 62 根包络）；`_1502_TTS_LF_Dubbing` exit 0（3/3 段成功，总时长 11.35 s，平均 RTF 1.515）；均以 1280×840 自动截图，证据在 `source-data\demo\`，截图在 `demos\screenshots\`
- **Delphi 兼容**：Studio 37.0 `dcc32` / `dcc64` 编译 6 个 TTS 接口单元（含 `TTS.Facade`）exit 0（L2，仅编译）
- **模型校验**：`download_models.py --check` 11/11 组模型完整；自有 ModelScope 旧合集仓 `PassByYou888/tts-lf-models`（514 文件、32,814,147,198 B）上传并核验 510/510 SHA256 一致；2026-12-22 拆分为 8 个每引擎独立仓 + 7 个扩展模型仓，公开 API 逐文件核对 11/11 通过；自有仓库实拉 `melotts-zh` 与 `kokoro` 通过
