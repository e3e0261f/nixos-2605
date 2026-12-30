{ pkgs, lib, ... }:
{
  # 1. 讓終端機與系統內支援 Hugging Face 的工具預設走鏡像站（必須在最外層）
  environment.variables = {
    HF_ENDPOINT = "https://hf-mirror.com";
  };

  # 2. Ollama 服務設定
  services.ollama = {
    enable = true;
    package = pkgs.ollama-vulkan;

    # ⚠️ 建議先註解掉自動同步，等確認 dae 規則沒問題、手動測試完再決定要不要開
    # （若想開，名稱也要改成從 hf-mirror.com 拉的 think 版本，免得從官方源抓又被清掉）
    # loadModels = [ "hf-mirror.com/lmstudio-community/Olmo-3-7B-Think-GGUF:Q4_K_M" ];
    # syncModels = true;

    environmentVariables = {
      OLLAMA_LLM_LIBRARY = "vulkan"; # 確保 RX 5700 XT 穩走 Vulkan，不誤觸 ROCm
      OLLAMA_FLASH_ATTENTION = "1";
      OLLAMA_KV_CACHE_TYPE = "q8_0"; # 大幅節省上下文記憶體佔用
      OLLAMA_CONTEXT_LENGTH = "8192";
      OLLAMA_KEEP_ALIVE = "2m"; # 閒置兩分鐘自動釋放記憶體
            # --- 新增下面两行 ---
      OLLAMA_MAX_LOADED_MODELS = "1"; # 严格限制显存里永远只留 1 个模型，防止切换模型时爆显存
      OLLAMA_NUM_PARALLEL = "1";      # 避免并发请求把 8192 上下文翻倍占用显存
    };
  };

  # 3. 完整的本地網頁操作介面 (預設 port 8080)（同樣必須在最外層）
  services.open-webui = {
    enable = true;
    environment = {
      HF_ENDPOINT = "https://hf-mirror.com";
      # --- 下面这些是你原本缺少的核心配置 ---
      ENABLE_WEB_SEARCH = "true";
      WEB_SEARCH_ENGINE = "searxng";
      SEARXNG_QUERY_URL = "http://127.0.0<query>";
      # 每次只抓 3 个最相关结果，保护你的 RX 5700 XT 8G 显存不溢出
      WEB_SEARCH_RESULT_COUNT = "3";
      # 每次喂给模型的切片调小、只取最精华的 2 段，速度翻倍且防乱码
      RAG_EMBEDDING_CHUNK_SIZE = "500";
      RAG_TOP_K = "2";
    };
  };

  # 4. 想走純終端機介面可裝 oterm
  environment.systemPackages = [ pkgs.oterm ];
  # 在本機架一個專屬給 AI 查資料的搜尋引擎（避開 8080 改用 8888）
  services.searx = {
    enable = true;
    redisCreateLocally = true;
    settings = {
      use_default_settings = true;
      server = {
        port = 8888;
        bind_address = "127.0.0.1";
        secret_key = "換成一串你自己的隨機亂數字串";
        limiter = false; # 私人本機用，關閉限流
      };
      search.formats = [
        "html"
        "json"
      ];
      outgoing.request_timeout = 6.0;

      engines = lib.mapAttrsToList (name: value: { inherit name; } // value) {
        # --- 獨立 / 開源 / 對節點較友善的引擎 ---
        "mojeek".disabled = false; # 英國獨立自建索引，不依賴巨頭
        "qwant".disabled = false; # 法國搜尋引擎
        "mwmbl".disabled = false; # 開源非營利搜尋引擎
        "yandex".disabled = false; # 俄系獨立索引，極少對代理跳驗證碼
        "wikipedia".disabled = false;
        "wikidata".disabled = false;

        # --- 查中文與日常最穩的備案（建議配合下面 dae 走直連） ---
        "baidu".disabled = false;
        # 如果你只把它當資料爬蟲不排斥的話，bing 其實非常穩；介意微軟的話這行可以刪掉
        "bing".disabled = false;

        # 把已經擋你代理 IP 的那三個先關掉，免得每次都在等它們報錯
        "brave".disabled = true;
        "duckduckgo".disabled = true;
        "startpage".disabled = true;
      };
    };
  };
}
