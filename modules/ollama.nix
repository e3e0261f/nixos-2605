{ pkgs, lib, ... }:
{
  services.ollama = {
    enable = true;
    # 建議從 unstable 引入；無獨顯用 ollama-cpu，有內顯/一般顯卡強烈建議試 ollama-vulkan
    package = pkgs.ollama-vulkan; 

    loadModels = [ "ministral-3:3b" "olmo-3:7b" ];
    syncModels = true; # 嚴格同步清單，沒列進來的模型會自動清掉

    environmentVariables = {
      OLLAMA_FLASH_ATTENTION = "1";
      OLLAMA_KV_CACHE_TYPE = "q8_0";  # 大幅節省上下文記憶體佔用
      OLLAMA_CONTEXT_LENGTH = "8192";
      OLLAMA_KEEP_ALIVE = "2m";       # 閒置兩分鐘自動釋放記憶體
    };
  };

  # 完整的本地網頁操作介面 (預設 port 8080)
  services.open-webui.enable = true;

  # 想走純終端機介面可裝 oterm
  environment.systemPackages = [ pkgs.oterm ];
}
