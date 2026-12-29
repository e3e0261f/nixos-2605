# /etc/nixos/modules/pipewire.nix
{ config, pkgs, ... }:
let
  # =========================================================================
  # 🎛️ 錄音棚頂部總控調音台（改完跑 nix-test 即可生效）
  # =========================================================================

  # 1. 低延遲時鐘與聲卡防破音緩衝（兼顧低延遲與零雜音）
  clockRate = 48000;
  clockQuantum = 256;         # 256 (5.33ms) 穩又快
  minQuantum = 128;           # 禁止降到 64，防止 ALC1150 破音
  alsaHeadroom = 128;         # 給板載聲卡 +2.67ms 安全餘量，專治噼啪聲
  alsaPeriodSize = 0;         # 0 = 跟隨 clockQuantum 自動適配
  alsaPeriodNum = 3;          # 3 個硬件週期緩衝，更抗抖動
  jackLatency = "256/48000";

  # 2. 500% 放大器基準倍率（平時在 pavucontrol 拉滑塊 0%~100% 實時縮放）
  boosterMult = 5.0;          # 5.0 = 500%，可改 3.0 ~ 10.0

  # 3. 空間卷積大場地菜單（取消註釋任意一行即可切換，平時在 pavucontrol 拉滑塊調混響大小）
  irDir = "/home/rhys/DOwn/EAsyeffects-main/FokkevanSaane";
  hallIrFile = "${irDir}/05Hall5.wav";                        # 機皇金色大廳（預設）
  # hallIrFile = "${irDir}/Schellingwoude.wav";              # 歐洲古大教堂
  # hallIrFile = "${irDir}/Buiksloot Rear.wav";              # 大教堂後排聽音位
  # hallIrFile = "${irDir}/Transformatorhuis wide.wav";      # 巨型挑高展廳
  # hallIrFile = "${irDir}/Factory Hall.wav";                # 巨型工業廠房
  # hallIrFile = "${irDir}/Forest 2.wav";                    # 森林自然聲場
  hallGain = 0.25;            # 25% 濕聲基準增益，避免與主聲疊加超過 0dB 破音

  # 4. 固定人聲鏈參數（已合體為單一模塊 Studio_Vocal_Chain）
  # 4a. 前級硬裁剪失真/破音（1.0 與 0.0 = 純淨直通；想開硬裁剪破音改 3.0 與 12.0）
  overdriveMult = 1.0;
  overdriveGain = 0.0;
  overdriveFreq = 1500.0;

  # 4b. 噪聲門限 Gate（防鎖喉平滑設定；gateRange 設 0.0 = 徹底關閉門限）
  gateThreshold = -60.0;
  gateAttackMs = 2.0;
  gateHoldMs = 300.0;
  gateDecayMs = 400.0;
  gateRange = -12.0;

  # 4c. 參數均衡 EQ（80Hz 高通去悶 + 3kHz 人聲清晰度）
  eqHighpassHz = 80.0;
  eqPresenceHz = 3000.0;
  eqPresenceGain = 2.5;

  # 4d. 電子管溫暖飽和 Valve
  tubeCharacter = 0.4;
  tubeDrive = 0.0;

  # 4e. SC4 立體聲壓縮器
  compThreshold = -18.0;
  compRatio = 3.5;
  compAttackMs = 20.0;
  compReleaseMs = 150.0;
  compMakeupGain = 3.0;

  # 4f. 終級防爆磚牆限幅器（留 3dB 餘量給並聯混響疊加，徹底消除削波破音）
  limiterLimitDb = -3.0;
  limiterReleaseSec = 0.05;
in
{
  # 1. 內核硬實時權限
  security.rtkit.enable = true;
  security.pam.loginLimits = [
    {
      domain = "@audio";
      item = "rtprio";
      type = "-";
      value = "95";
    }
    {
      domain = "@audio";
      item = "memlock";
      type = "-";
      value = "unlimited";
    }
    {
      domain = "@audio";
      item = "nice";
      type = "-";
      value = "-19";
    }
  ];

  users.users.rhys.extraGroups = [ "audio" ];
  services.pulseaudio.enable = false;

  # 2. 全域環境變數
  environment.variables = {
    SPA_SUPPORT_IO_URING = "true";
    LV2_PATH = "/run/current-system/sw/lib/lv2:$HOME/.lv2";
    LADSPA_PATH = "/run/current-system/sw/lib/ladspa:$HOME/.ladspa";
    VST_PATH = "/run/current-system/sw/lib/vst:$HOME/.vst";
    VST3_PATH = "/run/current-system/sw/lib/vst3:$HOME/.vst3";
  };

  # 3. PipeWire 核心服務
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    jack.enable = true;
    wireplumber.enable = true;

    extraConfig.pipewire."92-low-latency" = {
      "context.properties" = {
        "core.daemon" = true;
        "cpu.max-align" = 64;
        "support.io-uring" = true;
      };
    };

    extraLadspaPackages = [ pkgs.ladspaPlugins ];

    extraConfig.pipewire."99-pro-studio" = {
      "context.properties" = {
        "default.clock.rate" = clockRate;
        "default.clock.allowed-rates" = [
          44100
          48000
          88200
          96000
        ];
        "default.clock.quantum" = clockQuantum;
        "default.clock.min-quantum" = minQuantum;
        "default.clock.max-quantum" = 2048;
        "default.clock.quantum-limit" = 8192;
        "resample.quality" = 4;
      };
    };

    extraConfig.pipewire-pulse."99-studio-pulse" = {
      "pulse.properties" = {
        "pulse.min.req" = "${toString minQuantum}/48000";
        "pulse.default.req" = "${toString clockQuantum}/48000";
        "pulse.min.quantum" = "${toString minQuantum}/48000";
      };
    };

    extraConfig.jack."99-low-latency" = {
      "jack.properties" = {
        "node.latency" = jackLatency;
        "node.lock-quantum" = true;
      };
    };

    # 瀏覽器錄音自動連接最終雙聲道虛擬麥
    extraConfig.pipewire-pulse."99-chrome-pulse-routing" = {
      "stream.rules" = [
        {
          matches = [
            {
              "application.name" = "Google Chrome";
              "media.class" = "Stream/Input/Audio";
            }
          ];
          actions = {
            update-props = {
              "target.object" = "Studio_Vocal_Mic";
            };
          };
        }
      ];
    };

    # 獨立的雙聲道虛擬麥克風（給 Chrome / Discord / OBS 採集）
    extraConfig.pipewire."98-virtual-mic" = {
      "context.objects" = [
        {
          factory = "adapter";
          args = {
            "factory.name" = "support.null-audio-sink";
            "node.name" = "Studio_Vocal_Mic";
            "node.description" = "Studio Final Stereo Mic (給瀏覽器用)";
            "media.class" = "Audio/Source/Virtual";
            "audio.channels" = 2;
            "audio.position" = [
              "FL"
              "FR"
            ];
            "object.linger" = true;
            "monitor.passthrough" = true;
            "priority.session" = 4000;
            "priority.driver" = 4000;
          };
        }
      ];
    };

    # 物理聲卡純雙聲道（FL/FR）+ 適度防破音餘量 + 藍牙隔離直通
    wireplumber.extraConfig."10-pro-audio-card" = {
      "monitor.alsa.rules" = [
        {
          matches = [ { "device.name" = "alsa_card.pci-0000_00_1b.0"; } ];
          actions = {
            update-props = {
              "device.profile" = "pro-audio";
            };
          };
        }
        {
          matches = [
            { "node.name" = "alsa_output.pci-0000_00_1b.0.pro-output-0"; }
            { "node.name" = "alsa_input.pci-0000_00_1b.0.pro-input-0"; }
          ];
          actions = {
            update-props = {
              "session.suspend-timeout-seconds" = 0;
              "audio.channels" = 2;
              "audio.position" = [
                "FL"
                "FR"
              ];
              "api.alsa.headroom" = alsaHeadroom;
              "api.alsa.period-size" = alsaPeriodSize;
              "api.alsa.period-num" = alsaPeriodNum;
              "priority.session" = 2000;
              "priority.driver" = 2000;
            };
          };
        }
        {
          matches = [
            { "node.name" = "alsa_output.pci-0000_00_1b.0.pro-output-1"; }
            { "node.name" = "alsa_input.pci-0000_00_1b.0.pro-input-2"; }
          ];
          actions = {
            update-props = {
              "node.disabled" = true;
            };
          };
        }
      ];

      "monitor.bluez.properties" = {
        "bluez5.enable-sbc-xq" = true;
        "bluez5.enable-msbc" = true;
        "bluez5.enable-hw-volume" = true;
        "bluez5.roles" = [
          "a2dp_sink"
          "a2dp_source"
          "hfp_hf"
        ];
      };
      "monitor.bluez.rules" = [
        {
          matches = [ { "node.name" = "~bluez_input.*"; } ];
          actions = {
            update-props = {
              "target.object" = "alsa_output.pci-0000_00_1b.0.pro-output-0";
              "node.autoconnect" = true;
              "node.latency" = "2048/48000";
            };
          };
        }
      ];
    };

    # =======================================================
    # 🎚️ 錄音棚核心模塊（僅保留 500% 放大 + 合體人聲鏈 + 空間卷積）
    # =======================================================
    extraConfig.pipewire."99-studio-modules" = {
      "context.modules" = [
        # 1. 獨立 500%~1000% 音頻放大器（pavucontrol 滑塊控制，自帶 -2dB 防爆限幅）
        {
          name = "libpipewire-module-filter-chain";
          flags = [
            "ifexists"
            "nofail"
          ];
          args = {
            "node.description" = "SuperAudio · 500% - 1000%";
            "media.name" = "Audio_Booster";
            "filter.graph" = {
              nodes = [
                {
                  type = "builtin";
                  label = "linear";
                  name = "amp_l";
                  control = {
                    "Mult" = boosterMult;
                  };
                }
                {
                  type = "builtin";
                  label = "linear";
                  name = "amp_r";
                  control = {
                    "Mult" = boosterMult;
                  };
                }
                {
                  type = "ladspa";
                  plugin = "fast_lookahead_limiter_1913";
                  label = "fastLookaheadLimiter";
                  name = "limiter";
                  control = {
                    "Input gain (dB)" = 0.0;
                    "Limit (dB)" = -2.0;
                    "Release time (s)" = 0.05;
                  };
                }
              ];
              links = [
                {
                  output = "amp_l:Out";
                  input = "limiter:Input 1";
                }
                {
                  output = "amp_r:Out";
                  input = "limiter:Input 2";
                }
              ];
              inputs = [
                "amp_l:In"
                "amp_r:In"
              ];
              outputs = [
                "limiter:Output 1"
                "limiter:Output 2"
              ];
            };
            "capture.props" = {
              "node.name" = "Audio_Booster_In";
              "media.class" = "Audio/Sink";
              "node.latency" = "${toString clockQuantum}/48000";
              "audio.channels" = 2;
              "audio.position" = [
                "FL"
                "FR"
              ];
            };
            "playback.props" = {
              "node.name" = "Audio_Booster_Out";
              "node.description" = "SuperAudio · 500% (Out)";
              "node.passive" = true;
              "audio.channels" = 2;
              "audio.position" = [
                "FL"
                "FR"
              ];
            };
          };
        }

        # 2. 固定合體人聲鏈：Overdrive(可選) -> Gate -> EQ -> Tube -> SC4 壓縮 -> 磚牆限幅
        {
          name = "libpipewire-module-filter-chain";
          flags = [
            "ifexists"
            "nofail"
          ];
          args = {
            "node.description" = "FX · STUDIO · VOCAL CHAIN";
            "media.name" = "Studio_Vocal_Chain";
            "filter.graph" = {
              nodes = [
                {
                  type = "builtin";
                  label = "linear";
                  name = "drive_l";
                  control = {
                    "Mult" = overdriveMult;
                  };
                }
                {
                  type = "builtin";
                  label = "bq_peaking";
                  name = "clip_l";
                  control = {
                    "Freq" = overdriveFreq;
                    "Q" = 0.5;
                    "Gain" = overdriveGain;
                  };
                }
                {
                  type = "builtin";
                  label = "linear";
                  name = "drive_r";
                  control = {
                    "Mult" = overdriveMult;
                  };
                }
                {
                  type = "builtin";
                  label = "bq_peaking";
                  name = "clip_r";
                  control = {
                    "Freq" = overdriveFreq;
                    "Q" = 0.5;
                    "Gain" = overdriveGain;
                  };
                }

                {
                  type = "ladspa";
                  plugin = "gate_1410";
                  label = "gate";
                  name = "gate_l";
                  control = {
                    "Threshold (dB)" = gateThreshold;
                    "Attack (ms)" = gateAttackMs;
                    "Hold (ms)" = gateHoldMs;
                    "Decay (ms)" = gateDecayMs;
                    "Range (dB)" = gateRange;
                  };
                }
                {
                  type = "ladspa";
                  plugin = "gate_1410";
                  label = "gate";
                  name = "gate_r";
                  control = {
                    "Threshold (dB)" = gateThreshold;
                    "Attack (ms)" = gateAttackMs;
                    "Hold (ms)" = gateHoldMs;
                    "Decay (ms)" = gateDecayMs;
                    "Range (dB)" = gateRange;
                  };
                }

                {
                  type = "builtin";
                  label = "bq_highpass";
                  name = "hp_l";
                  control = {
                    "Freq" = eqHighpassHz;
                    "Q" = 0.707;
                  };
                }
                {
                  type = "builtin";
                  label = "bq_peaking";
                  name = "presence_l";
                  control = {
                    "Freq" = eqPresenceHz;
                    "Q" = 1.0;
                    "Gain" = eqPresenceGain;
                  };
                }
                {
                  type = "builtin";
                  label = "bq_highpass";
                  name = "hp_r";
                  control = {
                    "Freq" = eqHighpassHz;
                    "Q" = 0.707;
                  };
                }
                {
                  type = "builtin";
                  label = "bq_peaking";
                  name = "presence_r";
                  control = {
                    "Freq" = eqPresenceHz;
                    "Q" = 1.0;
                    "Gain" = eqPresenceGain;
                  };
                }

                {
                  type = "ladspa";
                  plugin = "valve_1209";
                  label = "valve";
                  name = "valve_l";
                  control = {
                    "Distortion character" = tubeCharacter;
                    "Distortion level" = tubeDrive;
                  };
                }
                {
                  type = "ladspa";
                  plugin = "valve_1209";
                  label = "valve";
                  name = "valve_r";
                  control = {
                    "Distortion character" = tubeCharacter;
                    "Distortion level" = tubeDrive;
                  };
                }

                {
                  type = "ladspa";
                  plugin = "sc4_1882";
                  label = "sc4";
                  name = "sc4";
                  control = {
                    "RMS/peak" = 0.5;
                    "Attack time (ms)" = compAttackMs;
                    "Release time (ms)" = compReleaseMs;
                    "Threshold level (dB)" = compThreshold;
                    "Ratio (1:n)" = compRatio;
                    "Knee radius (dB)" = 3.0;
                    "Makeup gain (dB)" = compMakeupGain;
                  };
                }

                {
                  type = "ladspa";
                  plugin = "fast_lookahead_limiter_1913";
                  label = "fastLookaheadLimiter";
                  name = "fastLookaheadLimiter";
                  control = {
                    "Input gain (dB)" = 0.0;
                    "Limit (dB)" = limiterLimitDb;
                    "Release time (s)" = limiterReleaseSec;
                  };
                }
              ];

              links = [
                {
                  output = "drive_l:Out";
                  input = "clip_l:In";
                }
                {
                  output = "clip_l:Out";
                  input = "gate_l:Input";
                }
                {
                  output = "gate_l:Output";
                  input = "hp_l:In";
                }
                {
                  output = "hp_l:Out";
                  input = "presence_l:In";
                }
                {
                  output = "presence_l:Out";
                  input = "valve_l:Input";
                }
                {
                  output = "valve_l:Output";
                  input = "sc4:Left input";
                }

                {
                  output = "drive_r:Out";
                  input = "clip_r:In";
                }
                {
                  output = "clip_r:Out";
                  input = "gate_r:Input";
                }
                {
                  output = "gate_r:Output";
                  input = "hp_r:In";
                }
                {
                  output = "hp_r:Out";
                  input = "presence_r:In";
                }
                {
                  output = "presence_r:Out";
                  input = "valve_r:Input";
                }
                {
                  output = "valve_r:Output";
                  input = "sc4:Right input";
                }

                {
                  output = "sc4:Left output";
                  input = "fastLookaheadLimiter:Input 1";
                }
                {
                  output = "sc4:Right output";
                  input = "fastLookaheadLimiter:Input 2";
                }
              ];

              inputs = [
                "drive_l:In"
                "drive_r:In"
              ];
              outputs = [
                "fastLookaheadLimiter:Output 1"
                "fastLookaheadLimiter:Output 2"
              ];
            };
            "capture.props" = {
              "node.name" = "Studio_Vocal_In";
              "media.class" = "Audio/Sink";
              "node.latency" = "${toString clockQuantum}/48000";
              "audio.channels" = 2;
              "audio.position" = [
                "FL"
                "FR"
              ];
            };
            "playback.props" = {
              "node.name" = "Studio_Vocal_Out";
              "node.description" = "FX · STUDIO · VOCAL CHAIN (Out)";
              "node.passive" = true;
              "audio.channels" = 2;
              "audio.position" = [
                "FL"
                "FR"
              ];
            };
          };
        }

        # 3. 獨立空間卷積（pavucontrol 單獨滑塊控制混響比例）
        {
          name = "libpipewire-module-filter-chain";
          flags = [
            "ifexists"
            "nofail"
          ];
          args = {
            "node.description" = "Spatial Convolver (空間卷積)";
            "media.name" = "Hall5 Wet Reverb";
            "filter.graph" = {
              nodes = [
                {
                  type = "builtin";
                  label = "convolver";
                  name = "convFL";
                  config = {
                    filename = hallIrFile;
                    channel = 0;
                    gain = hallGain;
                  };
                }
                {
                  type = "builtin";
                  label = "convolver";
                  name = "convFR";
                  config = {
                    filename = hallIrFile;
                    channel = 1;
                    gain = hallGain;
                  };
                }
              ];
              inputs = [
                "convFL:In"
                "convFR:In"
              ];
              outputs = [
                "convFL:Out"
                "convFR:Out"
              ];
            };
            "capture.props" = {
              "node.name" = "Hall5_Soundstage_Sink";
              "media.class" = "Audio/Sink";
              "node.latency" = "${toString clockQuantum}/48000";
              "audio.channels" = 2;
              "audio.position" = [
                "FL"
                "FR"
              ];
            };
            "playback.props" = {
              "node.name" = "Hall5_Soundstage_Output";
              "node.description" = "Spatial Convolver (Out)";
              "node.passive" = true;
              "audio.channels" = 2;
              "audio.position" = [
                "FL"
                "FR"
              ];
            };
          };
        }
      ];
    };
  };

  # =======================================================
  # 🔗 開機 / 重啟 PipeWire 自動按正確的 output_FL/FR 接線
  # =======================================================
  systemd.user.services.studio-auto-patch = {
    description = "Auto-patch PipeWire Low-Latency Studio Vocal Chain";
    wantedBy = [
      "default.target"
      "pipewire.service"
      "wireplumber.service"
    ];
    after = [
      "pipewire.service"
      "wireplumber.service"
    ];
    partOf = [
      "pipewire.service"
      "wireplumber.service"
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      PW_LINK="${pkgs.pipewire}/bin/pw-link"

      for i in $(seq 1 20); do
        if $PW_LINK -o 2>/dev/null | grep -q "Studio_Vocal_Out:output_FL" && \
           $PW_LINK -i 2>/dev/null | grep -q "Studio_Vocal_Mic:input_FL" && \
           $PW_LINK -o 2>/dev/null | grep -q "alsa_input.pci-0000_00_1b.0.pro-input-0:capture_FL"; then
          break
        fi
        sleep 0.5
      done

      # 1. 物理麥克風 -> 500% 放大器
      $PW_LINK "alsa_input.pci-0000_00_1b.0.pro-input-0:capture_FL" "Audio_Booster_In:playback_FL" 2>/dev/null || true
      $PW_LINK "alsa_input.pci-0000_00_1b.0.pro-input-0:capture_FR" "Audio_Booster_In:playback_FR" 2>/dev/null || true

      # 2. 500% 放大器(output) -> 整合人聲鏈
      $PW_LINK "Audio_Booster_Out:output_FL" "Studio_Vocal_In:playback_FL" 2>/dev/null || true
      $PW_LINK "Audio_Booster_Out:output_FR" "Studio_Vocal_In:playback_FR" 2>/dev/null || true

      # 3. 整合人聲鏈(output) -> 耳機反送 + 虛擬麥
      $PW_LINK "Studio_Vocal_Out:output_FL" "alsa_output.pci-0000_00_1b.0.pro-output-0:playback_FL" 2>/dev/null || true
      $PW_LINK "Studio_Vocal_Out:output_FR" "alsa_output.pci-0000_00_1b.0.pro-output-0:playback_FR" 2>/dev/null || true
      $PW_LINK "Studio_Vocal_Out:output_FL" "Studio_Vocal_Mic:input_FL" 2>/dev/null || true
      $PW_LINK "Studio_Vocal_Out:output_FR" "Studio_Vocal_Mic:input_FR" 2>/dev/null || true

      # 4. 空間卷積並聯混音送進耳機與虛擬麥
      $PW_LINK "Studio_Vocal_Out:output_FL" "Hall5_Soundstage_Sink:playback_FL" 2>/dev/null || true
      $PW_LINK "Studio_Vocal_Out:output_FR" "Hall5_Soundstage_Sink:playback_FR" 2>/dev/null || true
      $PW_LINK "Hall5_Soundstage_Output:output_FL" "alsa_output.pci-0000_00_1b.0.pro-output-0:playback_FL" 2>/dev/null || true
      $PW_LINK "Hall5_Soundstage_Output:output_FR" "alsa_output.pci-0000_00_1b.0.pro-output-0:playback_FR" 2>/dev/null || true
      $PW_LINK "Hall5_Soundstage_Output:output_FL" "Studio_Vocal_Mic:input_FL" 2>/dev/null || true
      $PW_LINK "Hall5_Soundstage_Output:output_FR" "Studio_Vocal_Mic:input_FR" 2>/dev/null || true
    '';
  };

  # =======================================================
  # 🛡️ 宣告式防呆：確保 /var/lib/alsa 目錄永遠存在
  # =======================================================
  systemd.tmpfiles.rules = [
    "d /var/lib/alsa 0755 root root -"
  ];

  # =======================================================
  # 🚀 開機硬體電路自動通電服務
  # =======================================================
  systemd.services.init-pro-audio-hardware = {
    description = "Initialize ALC1150 Codec for Pro Audio (Unmute & Line-In)";
    wantedBy = [ "multi-user.target" ];
    after = [ "sound.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      for i in $(seq 1 6); do
        if ${pkgs.alsa-utils}/bin/amixer -c PCH info >/dev/null 2>&1; then
          break
        fi
        sleep 0.5
      done

      ${pkgs.alsa-utils}/bin/alsactl restore || true
      ${pkgs.alsa-utils}/bin/amixer -c PCH sset 'Master' 100% unmute || true
      ${pkgs.alsa-utils}/bin/amixer -c PCH sset 'Headphone' 100% unmute || true
      ${pkgs.alsa-utils}/bin/amixer -c PCH sset 'Auto-Mute Mode' 'Disabled' || true

      ${pkgs.alsa-utils}/bin/amixer -c PCH sset 'Input Source',0 'Line' || true
      ${pkgs.alsa-utils}/bin/amixer -c PCH sset 'Line Boost',0 1 || true
      ${pkgs.alsa-utils}/bin/amixer -c PCH sset 'Line' 0% mute || true
      ${pkgs.alsa-utils}/bin/amixer -c PCH sset 'Capture',0 36% cap || true

      ${pkgs.alsa-utils}/bin/amixer -c PCH sset 'Input Source',1 'Rear Mic' || true
      ${pkgs.alsa-utils}/bin/amixer -c PCH sset 'Rear Mic Boost',0 0 || true
    '';
  };

  # 4. 系統工具
  environment.systemPackages = with pkgs; [
    pipewire
    qpwgraph
    pavucontrol
    ladspaPlugins
    x42-plugins
    zrythm
  ];
}
