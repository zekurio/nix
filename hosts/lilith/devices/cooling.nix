{pkgs, ...}: let
  # Hardware UIDs computed by coolercontrold for Lilith's sensors and fan controller.
  devices = {
    it8628 = "fa49f4645cba12961942172e0455e53675b4adbc2ed077a740863e40266e9803";
    cpu = "631becd7b71957c2c91892d40e47448c55dda8710a760abe103e79d17caf37f1";
    gpu = "5d3039305560fe681976d8de5a86d02bbea922fa53762475b81a89fbfc85d5e5";
    nvme0 = "07d06d4727b9223fb6f746b80aed89c831b2e765068e93a244dda766f0adf594";
    customSensors = "19e098e312e1b1b39163a343ea22b6ea17f18ec1a803ffe0ce44f5bacd6076ee";
  };

  profiles = {
    pumpe = "5c813349-4823-499c-a6d8-988d02a8b4d9";
    vrm = "vrm";
    vrmCpu = "vrm-cpu";
    vrmNvme = "vrm-nvme";
    intake = "c418fb62-dbba-4955-bb8d-842c784f91ec";
    radiator = "f7115959-a19a-4eb3-8d3c-2dc204ca2ac3";
    intakeCpu = "intake-cpu";
    intakeGpu = "intake-gpu";
    intakeNvme = "intake-nvme";
  };

  # coolercontrold parses temp_source and device-settings entries with
  # toml_edit's as_inline_table(), so pkgs.formats.toml cannot generate this
  # file. Validate the TOML syntax at build time instead.
  writeToml = name: content:
    pkgs.runCommand name {
      nativeBuildInputs = [pkgs.python3];
      inherit content;
      passAsFile = ["content"];
    } ''
      python3 -c 'import sys, tomllib; tomllib.load(open(sys.argv[1], "rb"))' "$contentPath"
      cp "$contentPath" "$out"
    '';

  configFile = writeToml "coolercontrol-config.toml" ''
    [devices]

    [legacy690]

    [device-settings.${devices.it8628}]
    fan1 = { profile_uid = "${profiles.pumpe}" }
    fan2 = { profile_uid = "${profiles.vrm}" }
    fan4 = { profile_uid = "${profiles.intake}" }
    fan5 = { profile_uid = "${profiles.radiator}" }

    [[profiles]]
    uid = "0"
    name = "Unmanaged"
    p_type = "Default"
    function_uid = "0"

    # Keep the AIO pump flat at 30% (~1300-1450 real RPM) during normal and
    # moderate loads to stay below its audible hum, and cap at 80% where the
    # Liquid Freezer III pump physically tops out.
    [[profiles]]
    uid = "${profiles.pumpe}"
    name = "Pumpe"
    p_type = "Graph"
    function_uid = "smooth-down"
    speed_profile = [[0.0, 30], [78.0, 30], [84.0, 50], [89.0, 80], [100.0, 80]]
    temp_source = { temp_name = "sensor1", device_uid = "${devices.customSensors}" }
    temp_min = 0.0
    temp_max = 100.0

    # Stay at or below 34% (~810 RPM) up to 74 C to keep radiator fans under
    # the 900-1150 RPM resonant hum band during typical loads.
    [[profiles]]
    uid = "${profiles.radiator}"
    name = "Radiator"
    p_type = "Graph"
    function_uid = "smooth-down"
    speed_profile = [[0.0, 25], [62.0, 25], [74.0, 34], [82.0, 58], [88.0, 85], [90.0, 100], [100.0, 100]]
    temp_source = { temp_name = "sensor1", device_uid = "${devices.customSensors}" }
    temp_min = 0.0
    temp_max = 100.0

    [[profiles]]
    uid = "${profiles.vrmCpu}"
    name = "VRM (CPU)"
    p_type = "Graph"
    function_uid = "smooth-down"
    speed_profile = [[0.0, 25], [74.0, 25], [84.0, 45], [90.0, 70], [100.0, 70]]
    temp_source = { temp_name = "sensor1", device_uid = "${devices.customSensors}" }
    temp_min = 0.0
    temp_max = 100.0

    [[profiles]]
    uid = "${profiles.vrmNvme}"
    name = "VRM (NVMe)"
    p_type = "Graph"
    function_uid = "smooth-down"
    speed_profile = [[0.0, 25], [62.0, 25], [72.0, 50], [78.0, 75], [100.0, 75]]
    temp_source = { temp_name = "temp1", device_uid = "${devices.nvme0}" }
    temp_min = 0.0
    temp_max = 100.0

    [[profiles]]
    uid = "${profiles.vrm}"
    name = "VRM"
    p_type = "Mix"
    function_uid = "0"
    mix_function_type = "Max"
    member_profile_uids = ["${profiles.vrmCpu}", "${profiles.vrmNvme}"]

    [[profiles]]
    uid = "${profiles.intakeCpu}"
    name = "Intake (CPU)"
    p_type = "Graph"
    function_uid = "smooth-down"
    speed_profile = [[0.0, 25], [70.0, 25], [80.0, 38], [88.0, 65], [92.0, 90], [100.0, 100]]
    temp_source = { temp_name = "sensor1", device_uid = "${devices.customSensors}" }
    temp_min = 0.0
    temp_max = 100.0

    [[profiles]]
    uid = "${profiles.intakeGpu}"
    name = "Intake (GPU)"
    p_type = "Graph"
    function_uid = "smooth-down"
    speed_profile = [[0.0, 25], [60.0, 25], [72.0, 42], [82.0, 70], [88.0, 100], [100.0, 100]]
    temp_source = { temp_name = "temp1", device_uid = "${devices.gpu}" }
    temp_min = 0.0
    temp_max = 100.0

    [[profiles]]
    uid = "${profiles.intakeNvme}"
    name = "Intake (NVMe)"
    p_type = "Graph"
    function_uid = "smooth-down"
    speed_profile = [[0.0, 25], [60.0, 25], [70.0, 45], [78.0, 75], [84.0, 100], [100.0, 100]]
    temp_source = { temp_name = "temp1", device_uid = "${devices.nvme0}" }
    temp_min = 0.0
    temp_max = 100.0

    [[profiles]]
    uid = "${profiles.intake}"
    name = "Intake"
    p_type = "Mix"
    function_uid = "0"
    mix_function_type = "Max"
    member_profile_uids = ["${profiles.intakeCpu}", "${profiles.intakeGpu}", "${profiles.intakeNvme}"]

    [[functions]]
    uid = "0"
    name = "Default Function"
    f_type = "Identity"

    [[functions]]
    uid = "smooth-down"
    name = "Smooth Hysteresis"
    f_type = "Standard"
    duty_minimum = 2
    duty_maximum = 4
    deviance = 2.0
    response_delay = 3
    only_downward = true
    threshold_hopping = true

    [settings]
    apply_on_boot = true
    liquidctl_integration = true
    hide_duplicate_devices = true
    no_init = false
    startup_delay = 0
    thinkpad_full_speed = false
    compress_payload = true
    drivetemp_suspend = false

    # 15s EMA of CPU Tctl smooths brief Zen 3 boost spikes while tracking
    # sustained load in line with the AIO loop's thermal mass.
    [[custom_sensors]]
    id = "sensor1"
    cs_type = "ExponentialMovingAvg"
    time_window_seconds = 15

    [[custom_sensors.sources]]
    temp_source = { temp_name = "temp1", device_uid = "${devices.cpu}" }
    weight = 1
  '';

  overridesFile = writeToml "coolercontrol-overrides.toml" ''
    [devices.${devices.customSensors}]
    device_name = "Custom Sensors"

    [devices.${devices.customSensors}.channels]
    sensor1 = { channel_label = "Sensor1", label = "CPU (EMA)" }

    [devices.${devices.gpu}]
    device_name = "AMD Radeon RX 6800"

    [devices.${devices.gpu}.channels]
    fan1 = { label = "GPU" }

    [devices.${devices.it8628}]
    device_name = "it8628"

    [devices.${devices.it8628}.channels]
    fan1 = { label = "Pumpe" }
    fan2 = { label = "VRM" }
    fan4 = { label = "Intake" }
    fan5 = { label = "Radiator" }
  '';
in {
  programs.coolercontrol.enable = true;

  # coolercontrold verifies that config.toml is writable at startup and stamps
  # detected devices back into it, so a read-only /nix/store symlink fails.
  # Installing writable copies in preStart keeps Nix declarative on every
  # switch/restart while preserving .passwd, .tokens and TLS keys in place.
  systemd.services.coolercontrold = {
    restartTriggers = [
      configFile
      overridesFile
    ];
    preStart = ''
      ${pkgs.coreutils}/bin/install -Dm644 ${configFile} /etc/coolercontrol/config.toml
      ${pkgs.coreutils}/bin/install -Dm644 ${overridesFile} /etc/coolercontrol/overrides.toml
    '';
  };
}
