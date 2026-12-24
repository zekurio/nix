{lib, ...}: let
  tenfold = names: lib.genAttrs names (_: "900");

  # Valheim Plus sections. The image reads VPCFG_<section>_<key> variables.
  # V+ modifiers are percentage changes: +100 doubles, +900 gives 10x, -100
  # removes. Production times are seconds per item, so a tenth of the default
  # gives 10x throughput. Stations advance once per second and fractions round
  # up.
  plus = {
    Game.enabled = "false";

    Experience = tenfold [
      "swords"
      "knives"
      "clubs"
      "polearms"
      "spears"
      "blocking"
      "axes"
      "bows"
      "elementalMagic"
      "bloodMagic"
      "unarmed"
      "pickaxes"
      "woodCutting"
      "crossbows"
      "jump"
      "sneak"
      "run"
      "swim"
      "fishing"
      "cooking"
      "farming"
      "crafting"
      "ride"
    ];

    Gathering = tenfold [
      "dropChance"
      "wood"
      "fineWood"
      "coreWood"
      "elderBark"
      "yggdrasilWood"
      "blackwood"
      "stone"
      "grausten"
      "blackMarble"
      "copperOre"
      "tinOre"
      "ironScrap"
      "silverOre"
      "copperScrap"
      "flametalOre"
      "chitin"
      "feather"
      "proustitePowder"
    ];

    Pickable = tenfold [
      "edibles"
      "flowersAndIngredients"
      "materials"
      "valuables"
      "surtlingCores"
      "blackCores"
      "questItems"
    ];

    Beehive = {
      # Seconds per honey: 120 gives 10x production; capacity scales with it.
      honeyProductionSpeed = "120";
      maximumHoneyPerBeehive = "40";
    };

    Items = {
      itemStackMultiplier = "700";
      noTeleportPrevention = "true";
    };

    # The global loot multiplier also multiplies trophies and boss rewards.
    LootDrop = {
      lootDropAmountMultiplier = "900";
      # Drop chances saturate at 100%; 1000x guarantees anything at 0.1% or above.
      lootDropChanceMultiplier = "99900";
    };

    Inventory = {
      playerInventoryRows = "8";
      woodChestRows = "10";
      personalChestRows = "20";
      ironChestRows = "20";
      blackmetalChestRows = "20";
    };

    CraftFromChest = {
      checkFromWorkbench = "true";
      range = "40";
    };

    Workbench = {
      workbenchRange = "100";
      # Otherwise spawn suppression inherits the expanded build radius.
      workbenchEnemySpawnRange = "20";
    };

    Kiln = {
      productionSpeed = "2";
      autoFuel = "true";
      autoDeposit = "true";
      autoRange = "10";
      dontProcessFineWood = "true";
      dontProcessRoundLog = "true";
      stopAutoFuelThreshold = "200";
    };

    Smelter = {
      productionSpeed = "3";
      autoFuel = "true";
      autoDeposit = "true";
      autoRange = "10";
    };

    Furnace = {
      productionSpeed = "3";
      autoFuel = "true";
      autoDeposit = "true";
      autoRange = "10";
    };

    EitrRefinery = {
      productionSpeed = "4";
      autoFuel = "true";
      autoDeposit = "true";
      autoRange = "10";
    };

    FrigidKiln.productionSpeed = "3";
    FrostFoundry.productionSpeed = "5";

    Windmill = {
      productionSpeed = "1";
      # Weak wind would otherwise slow it below the configured speed.
      ignoreWindIntensity = "true";
    };

    SpinningWheel.productionSpeed = "3";
    Fermenter.fermenterDuration = "240";

    SapCollector = {
      # Capacity scales with speed, as for beehives.
      sapProductionSpeed = "6";
      maximumSapPerCollector = "100";
    };

    Player = {
      baseMaximumWeight = "1000";
      baseMegingjordBuff = "500";
      deathPenaltyMultiplier = "-100";
      autoRepair = "true";
      cropNotifier = "true";
      reequipItemsAfterSwimming = "true";
    };

    Map = {
      shareMapProgression = "true";
      displayCartsAndBoats = "true";
    };

    FireSource.torches = "true";
  };
in {
  services.homelab.valheim = {
    serverName = "Die geilsten Gamer e.V. (nicht offiziell)";
    public = true;
    extraEnvironment =
      {
        # Keep both ID formats for legacy and platform-prefixed admin checks.
        ADMINLIST_IDS = "76561198111376416 Steam_76561198111376416";
      }
      // lib.concatMapAttrs (section: settings:
        lib.mapAttrs' (key: lib.nameValuePair "VPCFG_${section}_${key}")
        ({enabled = "true";} // settings))
      plus;
  };
}
