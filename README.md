# Meteo Vehicle Capture

Simple vehicle image capture tool for FiveM. Creates transparent PNG/WebP images from vehicles.

## Credits

- Green screen processing based on [Bentix's fivem-greenscreener](https://github.com/Bentix-cs/fivem-greenscreener)
- Screenshot functionality uses [itschip's screencapture](https://github.com/itschip/screencapture)

## Requirements

- [screencapture](https://github.com/itschip/screencapture) resource

## Commands

| Command | Description |
|---------|-------------|
| `/veh-c [model]` | Capture a single vehicle (e.g., `/veh-c adder`) |
| `/veh-c-all` | Capture all vehicles from `in/vehicles.lua` |
| `/veh-c-adjust [model]` | Adjust camera settings for a vehicle |

## Configuration

Edit `config.lua` to change:

- `Config.OutputSize` - Image size (256, 512, or 1024)
- `Config.OutputFormat` - 'webp' or 'png'
- `Config.DefaultVehicleCamera` - Default camera angles
- `Config.VehicleCamera` - Per-vehicle camera overrides

## Adding Vehicles

Edit `in/vehicles.lua` with your vehicle list:

```lua
{
    'adder',
    'zentorno',
    't20',
    -- Add more models here
}
```

## Adjusting Camera

1. Run `/veh-c-adjust adder`
2. Use controls to adjust:
   - `← →` - Rotate vehicle
   - `A / D` - Orbit camera
   - `↑ ↓` - Adjust height
   - `Scroll` - Adjust distance
   - `W / S` - Adjust pitch
3. Press `Enter` to print config to F8 console
4. Copy the output to `Config.VehicleCamera` in config.lua

## Output

Images are saved to `meteo-vehiclecapture/images/` folder.