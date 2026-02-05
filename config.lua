Config = {}

-- Per-vehicle camera overrides (optional)
-- ['model'] = { fov = 50, zOffset = 1.2, distance = 5.0, heading = 33, vehicleHeading = 133, pitch = 20 }
Config.VehicleCamera = {
    -- Examples:
    -- ['adder'] = { fov = 50, zOffset = 0.5, distance = 6.0, heading = 25.0, vehicleHeading = 130.0, pitch = 15 },
}

-- Default camera settings for all vehicles
Config.DefaultVehicleCamera = {
    fov = 50.0,
    zOffset = 1.21,
    distance = 5.0,
    heading = 33.0,
    vehicleHeading = 133.0,
    pitch = 20
}

Config.GreenScreenProp = 'prop_big_cin_screen'
Config.GreenScreenOffsets = {
    vector3(0.0, 0.0, 15.0),
    vector3(0.0, 0.0, 0.0),
    vector3(0.0, 0.0, -15.0),
}

Config.StudioLocation = vector3(628.8900, 1419.6689, 2403.6514)
Config.OutputSize = 512
Config.OutputFormat = 'webp'
Config.GreenThreshold = 120
Config.GreenDiff = 40
Config.CropBottom = 80
Config.CropRight = 80
Config.CaptureDelay = 500
Config.Weather = 'EXTRASUNNY'
Config.Time = { hour = 12, minute = 0, second = 0 }
Config.FreezeTime = true

Config.AdjustControls = {
    rotateLeft = 174,       -- LEFT ARROW
    rotateRight = 175,      -- RIGHT ARROW
    cameraLeft = 34,        -- A
    cameraRight = 35,       -- D
    moveUp = 27,            -- UP ARROW
    moveDown = 173,         -- DOWN ARROW
    distanceIn = 241,       -- SCROLL UP
    distanceOut = 242,      -- SCROLL DOWN
    pitchUp = 32,           -- W
    pitchDown = 33,         -- S
    confirm = 191,          -- ENTER
    cancel = 194,           -- BACKSPACE
}