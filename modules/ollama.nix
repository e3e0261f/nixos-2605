{ pkgs, lib, ... }:
{
  # 1. 讓終端機與系統內支援 Hugging Face 的工具預設走鏡像站（必須在最外層）
  environment.variables = {
    HF_ENDPOINT = "https://hf-mirror.com";
  };

    # 6. 本地自動化工作流工廠 n8n (預設 port 5678)
  services.n8n = {
    enable = true;
    environment = {
      # 允許 n8n 訪問本機的 Ollama 和 SearXNG
      N8N_HOST = "127.0.0.1";
      N8N_PORT = "5678";
      WEBHOOK_URL = "http://127.0.0";
      # 關閉遙測上報，保持純本地離線隱私
      N8N_DIAGNOSTICS_ENABLED = "false";
    };
  };

  # 2. Ollama 服務設定（針對 RX 5700 XT 8GB 顯存深度優化）
  services.ollama = {
    enable = true;
    package = pkgs.ollama-vulkan;

    environmentVariables = {
      OLLAMA_LLM_LIBRARY = "vulkan"; # 確保 RX 5700 XT 穩走 Vulkan，不誤觸 ROCm
      OLLAMA_FLASH_ATTENTION = "1"; # 開啟閃電注意力加速
      OLLAMA_KV_CACHE_TYPE = "q4_0"; # 注意力記憶極致壓縮，8GB 顯存抗長對話核心參數
      OLLAMA_CONTEXT_LENGTH = "65535"; # 鎖定黃金上下文長度，防止溢出到系統內存變卡
      OLLAMA_KEEP_ALIVE = "2m"; # 閒置兩分鐘自動釋放顯存
      OLLAMA_MAX_LOADED_MODELS = "1"; # 嚴格限制顯存裡永遠只留 1 個模型
      OLLAMA_NUM_PARALLEL = "1"; # 關閉並發，避免上下文翻倍佔用顯存
    };
  };

  # 3. 完整的本地網頁操作介面 (預設 port 8080)
  services.open-webui = {
    enable = true;
    environment = {
      HF_ENDPOINT = "https://hf-mirror.com";
      OLLAMA_API_BASE_URL = "http://127.0.0.1:11434";

      # --- 聯網搜尋與防斷線核心配置 ---
      ENABLE_WEB_SEARCH = "true";
      WEB_SEARCH_ENGINE = "searxng";
      # 修正後的完整 SearXNG 接口地址（務必保留完整路徑）
      SEARXNG_QUERY_URL = "http://127.0.0<query>";

      # 每次只抓 3 個最相關結果，保護顯存不溢出
      WEB_SEARCH_RESULT_COUNT = "3";
      # 【最關鍵防卡防斷開關】跳過冗長網頁全文抓取，僅使用搜尋引擎提煉的精華摘要
      BYPASS_WEB_SEARCH_WEB_LOADER = "true";

      # 切片與召回限制（防亂碼與加速）
      RAG_EMBEDDING_CHUNK_SIZE = "500";
      RAG_TOP_K = "2";
    };
  };

  # 4. 想走純終端機介面可裝 oterm
  environment.systemPackages = [ pkgs.oterm ];

  # 5. 本機專屬 AI 搜尋引擎 (port 8888)
  services.searx = {
    enable = true;
    redisCreateLocally = true;
    settings = {
      use_default_settings = true;
      server = {
        port = 8888;
        bind_address = "127.0.0.1";
        # 建議終端執行 `openssl rand -hex 32` 生成一串隨機字符替換下面這行
        secret_key = "a9f8e7d6c5b4a3f2e1d0c9b8a7f6e5d4c3b2a1f0e9d8c7b6a5f4e3d2c1b0a9f8";
        limiter = false; # 私人本機用，關閉限流
      };
      search.formats = [
        "html"
        "json"
      ];
      outgoing.request_timeout = 6.0;

      engines = lib.mapAttrsToList (name: value: { inherit name; } // value) {
        # --- 獨立 / 開源 / 對節點較友善的引擎 ---
        "mojeek".disabled = false;
        "qwant".disabled = false;
        "mwmbl".disabled = false;
        "yandex".disabled = false;
        "wikipedia".disabled = false;
        "wikidata".disabled = false;

        # --- 查中文與日常最穩的備案 ---
        "baidu".disabled = false;
        "bing".disabled = false;

        # --- 關閉容易跳驗證碼的引擎 ---
        "brave".disabled = true;
        "duckduckgo".disabled = true;
        "startpage".disabled = true;
      };
    };
  };
}
