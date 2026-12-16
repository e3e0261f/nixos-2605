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
    };
  };

  # 3. 完整的本地網頁操作介面 (預設 port 8080)（同樣必須在最外層）
  services.open-webui = {
    enable = true;
    environment = {
      HF_ENDPOINT = "https://hf-mirror.com";
    };
  };

  # 4. 想走純終端機介面可裝 oterm
  environment.systemPackages = [ pkgs.oterm ];
  # 在本機架一個專屬給 AI 查資料的搜尋引擎（避開 8080 改用 8888）
  services.searx = {
    enable = true;
    redisCreateLocally = true;
    settings = {
      server = {
        port = 8888;
        bind_address = "127.0.0.1";
        secret_key = "隨便換成一串你自己的亂數字串";
      };
      # ⚠️ 一定要開啟 json 格式，否則 Open WebUI 讀不到結果！
      search.formats = [
        "html"
        "json"
      ];
    };
  };
}
