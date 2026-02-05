local isCapturing = false
local currentCam = nil
local greenScreenProps = {}
local captureVehicle = nil
local originalCoords = nil
local originalHeading = nil
local isAdjusting = false
local pendingCapture = nil
local currentCamSettings = nil
local currentVehicleModel = nil

local adjustState = {
    heading = 0.0,
    cameraHeading = 0.0,
    zOffset = 0.0,
    fov = 50.0,
    distance = 0.0,
    pitch = 0.0
}

local function ShowNotification(message, type)
    type = type or 'info'
    SendNUIMessage({
        action = 'notification',
        message = message,
        type = type
    })
end

local function ShowProgress(current, total, modelName)
    SendNUIMessage({
        action = 'showProgress',
        text = '[Vehicles] ' .. modelName,
        current = current,
        total = total
    })
end

local function HideProgress()
    SendNUIMessage({ action = 'hideProgress' })
end

local function LoadModel(model)
    local hash = type(model) == 'string' and GetHashKey(model) or model
    if not IsModelValid(hash) then
        return false
    end
    RequestModel(hash)
    local timeout = 0
    while not HasModelLoaded(hash) and timeout < 100 do
        Wait(10)
        timeout = timeout + 1
    end
    return HasModelLoaded(hash)
end

local function SetWeatherTime()
    SetRainLevel(0.0)
    SetWeatherTypePersist(Config.Weather)
    SetWeatherTypeNow(Config.Weather)
    SetWeatherTypeNowPersist(Config.Weather)
    NetworkOverrideClockTime(Config.Time.hour, Config.Time.minute, Config.Time.second)
    if Config.FreezeTime then
        NetworkOverrideClockMillisecondsPerGameMinute(999999999)
    end
end

local function GetFileExtension()
    return '.' .. (Config.OutputFormat or 'webp')
end

local function UpdateNUIConfig()
    SendNUIMessage({
        action = 'updateConfig',
        config = {
            greenThreshold = Config.GreenThreshold,
            greenDiff = Config.GreenDiff,
            outputSize = Config.OutputSize,
            outputFormat = Config.OutputFormat or 'webp',
            cropBottom = Config.CropBottom or 80,
            cropRight = Config.CropRight or 80
        }
    })
end

RegisterNUICallback('imageProcessed', function(data, cb)
    if data.success and data.image then
        TriggerServerEvent('meteo-vehiclecapture:saveImage', data.image, data.filename)
    end
    cb('ok')
end)

RegisterNetEvent('meteo-vehiclecapture:imageSaved', function(success, filename)
    if pendingCapture then
        pendingCapture(success)
        pendingCapture = nil
    end
end)

local function SetupStudio()
    local playerPed = PlayerPedId()
    SetWeatherTime()
    originalCoords = GetEntityCoords(playerPed)
    originalHeading = GetEntityHeading(playerPed)
    SetEntityCoords(playerPed, Config.StudioLocation.x, Config.StudioLocation.y, Config.StudioLocation.z + 5.0, false, false, false, false)
    FreezeEntityPosition(playerPed, true)
    SetEntityVisible(playerPed, false, false)
    DisableIdleCamera(true)

    local propHash = GetHashKey(Config.GreenScreenProp)
    LoadModel(propHash)

    for _, offset in ipairs(Config.GreenScreenOffsets) do
        local pos = Config.StudioLocation + offset
        local prop = CreateObject(propHash, pos.x, pos.y, pos.z, false, false, false)
        FreezeEntityPosition(prop, true)
        table.insert(greenScreenProps, prop)
    end

    DisplayRadar(false)
    DisplayHud(false)
    UpdateNUIConfig()
    Wait(1000)
    SetWeatherTime()
end

local function CleanupStudio()
    for _, prop in ipairs(greenScreenProps) do
        if DoesEntityExist(prop) then
            DeleteEntity(prop)
        end
    end
    greenScreenProps = {}

    if captureVehicle and DoesEntityExist(captureVehicle) then
        DeleteEntity(captureVehicle)
        captureVehicle = nil
    end

    if currentCam then
        RenderScriptCams(false, true, 500, true, true)
        DestroyCam(currentCam, true)
        currentCam = nil
    end

    currentCamSettings = nil
    currentVehicleModel = nil

    local playerPed = PlayerPedId()
    if originalCoords then
        SetEntityCoords(playerPed, originalCoords.x, originalCoords.y, originalCoords.z, false, false, false, false)
        SetEntityHeading(playerPed, originalHeading)
    end
    FreezeEntityPosition(playerPed, false)
    SetEntityVisible(playerPed, true, true)
    DisplayRadar(true)
    DisplayHud(true)
    DisableIdleCamera(false)

    if Config.FreezeTime then
        NetworkOverrideClockMillisecondsPerGameMinute(30000)
    end

    originalCoords = nil
    originalHeading = nil
    isCapturing = false
    isAdjusting = false
end

local function SetupCamera(entity, camSettings)
    currentCamSettings = camSettings

    if currentCam then
        DestroyCam(currentCam, true)
    end

    local entityCoords = GetEntityCoords(entity)
    local fov = camSettings.fov or 50
    local zOffset = camSettings.zOffset or 1.0
    local distance = camSettings.distance or 5.0

    if isAdjusting then
        zOffset = zOffset + adjustState.zOffset
        distance = distance + adjustState.distance
        fov = adjustState.fov
    end

    if not isAdjusting then
        if camSettings.vehicleHeading then
            SetEntityHeading(entity, camSettings.vehicleHeading)
        end
    end

    local cameraHeading = camSettings.heading or GetEntityHeading(entity)
    local rad = math.rad(cameraHeading + 180)
    local camX = entityCoords.x + math.sin(rad) * distance
    local camY = entityCoords.y + math.cos(rad) * distance
    local camZ = entityCoords.z + zOffset

    local pitch = camSettings.pitch or 0
    if isAdjusting then
        pitch = adjustState.pitch
    end
    local pitchOffset = math.tan(math.rad(pitch)) * distance
    local lookZ = entityCoords.z + zOffset - pitchOffset

    currentCam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(currentCam, camX, camY, camZ)
    PointCamAtCoord(currentCam, entityCoords.x, entityCoords.y, lookZ)
    SetCamFov(currentCam, fov)
    SetCamActive(currentCam, true)
    RenderScriptCams(true, true, 500, true, true)
    Wait(500)
end

local function CaptureScreenshot(filename, callback)
    pendingCapture = callback
    Wait(100)

    exports['screencapture']:requestScreenshot({ encoding = 'png' }, function(data)
        if data then
            SendNUIMessage({
                action = 'processImage',
                image = data,
                filename = filename
            })
        else
            if pendingCapture == callback then
                pendingCapture = nil
                callback(false)
            end
        end
    end)

    SetTimeout(15000, function()
        if pendingCapture == callback then
            pendingCapture = nil
            callback(false)
        end
    end)
end

local function AwaitCapture(filename)
    local done = false
    local success = false

    CaptureScreenshot(filename, function(result)
        success = result
        done = true
    end)

    local timeout = 0
    while not done and timeout < 150 do
        Wait(100)
        timeout = timeout + 1
    end

    Wait(500)
    return success
end

local function CaptureOneVehicle(model)
    local hash = GetHashKey(model)

    if not IsModelAVehicle(hash) then
        ShowNotification('Not a valid vehicle: ' .. model, 'error')
        return false
    end

    if not LoadModel(hash) then
        ShowNotification('Failed to load: ' .. model, 'error')
        return false
    end

    local camSettings = Config.VehicleCamera[model] or Config.DefaultVehicleCamera
    currentCamSettings = camSettings

    local pos = Config.StudioLocation
    local vehicle = CreateVehicle(hash, pos.x, pos.y, pos.z + 5.0, camSettings.vehicleHeading or 0.0, false, false)

    if not DoesEntityExist(vehicle) then
        ShowNotification('Failed to create: ' .. model, 'error')
        return false
    end

    captureVehicle = vehicle
    currentVehicleModel = model
    FreezeEntityPosition(vehicle, true)
    SetVehicleOnGroundProperly(vehicle)
    SetVehicleWindowTint(vehicle, 1)
    Wait(100)

    if camSettings.vehicleHeading then
        SetEntityHeading(vehicle, camSettings.vehicleHeading)
    end

    SetupCamera(vehicle, camSettings)
    Wait(500)

    local filename = model .. GetFileExtension()

    if not isCapturing then
        if DoesEntityExist(vehicle) then
            DeleteEntity(vehicle)
        end
        captureVehicle = nil
        return false
    end

    AwaitCapture(filename)
    Wait(500)

    if DoesEntityExist(vehicle) then
        DeleteEntity(vehicle)
    end
    captureVehicle = nil
    SetModelAsNoLongerNeeded(hash)

    Wait(Config.CaptureDelay)
    return true
end

local function UpdateAdjustmentCamera(camSettings, baseCameraHeading)
    if not currentCam or not camSettings then return end

    local entity = captureVehicle
    if not entity or not DoesEntityExist(entity) then return end

    local entityCoords = GetEntityCoords(entity)
    local distance = (camSettings.distance or 5.0) + adjustState.distance

    local model = GetEntityModel(entity)
    local min, max = GetModelDimensions(model)
    local height = max.z - min.z
    local zOffset = (camSettings.zOffset or (height * 0.6)) + adjustState.zOffset

    SetEntityHeading(entity, adjustState.heading)

    local finalCameraHeading = baseCameraHeading + adjustState.cameraHeading
    local rad = math.rad(finalCameraHeading + 180)
    local camX = entityCoords.x + math.sin(rad) * distance
    local camY = entityCoords.y + math.cos(rad) * distance
    local camZ = entityCoords.z + zOffset

    local baseLookZ = entityCoords.z + (camSettings.zOffset or (height * 0.5)) + adjustState.zOffset
    local pitchOffset = math.tan(math.rad(adjustState.pitch)) * distance
    local lookZ = baseLookZ - pitchOffset

    SetCamCoord(currentCam, camX, camY, camZ)
    PointCamAtCoord(currentCam, entityCoords.x, entityCoords.y, lookZ)
    SetCamFov(currentCam, adjustState.fov)
end

-- Commands

RegisterCommand('veh-c', function(source, args)
    local model = args[1]

    if not model then
        ShowNotification('Usage: /veh-c [model_name]', 'error')
        return
    end

    if isCapturing or isAdjusting then
        ShowNotification('Capture already in progress', 'error')
        return
    end

    CreateThread(function()
        isCapturing = true
        SetupStudio()
        CaptureOneVehicle(model)
        CleanupStudio()
        ShowNotification('Capture complete: ' .. model, 'success')
    end)
end, false)

RegisterCommand('veh-c-all', function()
    if isCapturing or isAdjusting then
        ShowNotification('Capture already in progress', 'error')
        return
    end

    CreateThread(function()
        local vehicleList = LoadResourceFile(GetCurrentResourceName(), 'in/vehicles.lua')
        if not vehicleList then
            ShowNotification('Error: in/vehicles.lua not found', 'error')
            return
        end

        local func, err = load('return ' .. vehicleList)
        if not func then
            ShowNotification('Error parsing vehicles.lua', 'error')
            return
        end

        local vehicles = func()
        if not vehicles or type(vehicles) ~= 'table' then
            ShowNotification('Error: vehicles.lua must return a table', 'error')
            return
        end

        isCapturing = true
        SetupStudio()

        local totalCaptures = 0
        ShowNotification('Starting batch capture of ' .. #vehicles .. ' vehicles...', 'info')

        for i, model in ipairs(vehicles) do
            if not isCapturing then break end

            ShowProgress(i, #vehicles, model)
            print(('[meteo-vehiclecapture] Capturing %d/%d: %s'):format(i, #vehicles, model))

            local hash = GetHashKey(model)
            local camSettings = Config.VehicleCamera[model] or Config.DefaultVehicleCamera
            currentCamSettings = camSettings

            if IsModelAVehicle(hash) and LoadModel(hash) then
                local pos = Config.StudioLocation
                local vehicle = CreateVehicle(hash, pos.x, pos.y, pos.z + 5.0, camSettings.vehicleHeading or 0.0, false, false)

                if DoesEntityExist(vehicle) then
                    captureVehicle = vehicle
                    currentVehicleModel = model
                    FreezeEntityPosition(vehicle, true)
                    SetVehicleOnGroundProperly(vehicle)
                    SetVehicleWindowTint(vehicle, 1)
                    Wait(100)

                    if camSettings.vehicleHeading then
                        SetEntityHeading(vehicle, camSettings.vehicleHeading)
                    end

                    SetupCamera(vehicle, camSettings)
                    Wait(500)

                    local filename = model .. GetFileExtension()
                    AwaitCapture(filename)
                    totalCaptures = totalCaptures + 1

                    Wait(500)

                    if DoesEntityExist(vehicle) then
                        DeleteEntity(vehicle)
                    end
                    captureVehicle = nil

                    Wait(Config.CaptureDelay)
                end

                SetModelAsNoLongerNeeded(hash)
            else
                print(('[meteo-vehiclecapture] Skipping invalid vehicle: %s'):format(model))
            end
        end

        HideProgress()
        CleanupStudio()
        ShowNotification('Batch complete: ' .. totalCaptures .. ' images', 'success')
    end)
end, false)

RegisterCommand('veh-c-adjust', function(source, args)
    local model = args[1]

    if not model then
        ShowNotification('Usage: /veh-c-adjust [model_name]', 'error')
        return
    end

    if isCapturing or isAdjusting then
        ShowNotification('Already in capture/adjust mode', 'error')
        return
    end

    local hash = GetHashKey(model)

    if not IsModelAVehicle(hash) then
        ShowNotification('Not a valid vehicle: ' .. model, 'error')
        return
    end

    if not LoadModel(hash) then
        ShowNotification('Failed to load: ' .. model, 'error')
        return
    end

    SetupStudio()

    local camSettings = Config.VehicleCamera[model] or Config.DefaultVehicleCamera
    currentCamSettings = camSettings

    local pos = Config.StudioLocation
    local vehicle = CreateVehicle(hash, pos.x, pos.y, pos.z + 5.0, camSettings.vehicleHeading or 0.0, false, false)

    if not DoesEntityExist(vehicle) then
        ShowNotification('Failed to create: ' .. model, 'error')
        CleanupStudio()
        return
    end

    captureVehicle = vehicle
    currentVehicleModel = model
    FreezeEntityPosition(vehicle, true)
    SetVehicleOnGroundProperly(vehicle)
    SetVehicleWindowTint(vehicle, 1)
    Wait(1000)

    local model_dims = GetEntityModel(vehicle)
    local min, max = GetModelDimensions(model_dims)
    local height = max.z - min.z

    -- Setup initial camera
    if currentCam then
        DestroyCam(currentCam, false)
        SetCamActive(currentCam, false)
        currentCam = nil
    end
    Wait(100)

    local entityCoords = GetEntityCoords(vehicle)
    local fov = camSettings.fov or 50.0
    local distance = camSettings.distance or 5.0
    local zOffset = camSettings.zOffset or (height * 0.6)

    if camSettings.vehicleHeading then
        SetEntityHeading(vehicle, camSettings.vehicleHeading)
    end

    local cameraHeading = camSettings.heading or GetEntityHeading(vehicle)
    local rad = math.rad(cameraHeading + 180)
    local camX = entityCoords.x + math.sin(rad) * distance
    local camY = entityCoords.y + math.cos(rad) * distance
    local camZ = entityCoords.z + zOffset

    local pitch = camSettings.pitch or 0
    local baseLookZ = entityCoords.z + zOffset
    local pitchOffset = math.tan(math.rad(pitch)) * distance
    local lookZ = baseLookZ - pitchOffset

    currentCam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(currentCam, camX, camY, camZ)
    PointCamAtCoord(currentCam, entityCoords.x, entityCoords.y, lookZ)
    SetCamFov(currentCam, fov)
    SetCamActive(currentCam, true)
    RenderScriptCams(true, true, 500, true, true)
    Wait(1000)

    local baseCameraHeading = camSettings.heading or GetEntityHeading(vehicle)
    local baseVehicleHeading = camSettings.vehicleHeading or 0

    adjustState.heading = baseVehicleHeading
    adjustState.cameraHeading = 0.0
    adjustState.zOffset = 0.0
    adjustState.distance = 0.0
    adjustState.fov = camSettings.fov or 50.0
    adjustState.pitch = camSettings.pitch or 0.0

    isAdjusting = true
    ShowNotification('Adjustment mode ON', 'info')

    SendNUIMessage({
        action = 'showControls',
        title = 'ADJUSTMENT MODE',
        controls = {
            { key = '< >', desc = 'Rotate Vehicle' },
            { key = 'A / D', desc = 'Orbit Camera' },
            { key = 'UP/DOWN', desc = 'Height' },
            { key = 'Scroll', desc = 'Distance' },
            { key = 'W / S', desc = 'Pitch' },
            { key = 'Enter', desc = 'Save Config' },
            { key = 'Backspace', desc = 'Cancel' }
        }
    })

    print(('[meteo-vehiclecapture] Adjusting: %s | FOV: %.0f Z: %.2f Dist: %.1f Head: %.0f'):format(
        model,
        currentCamSettings.fov or 50,
        currentCamSettings.zOffset or 0.0,
        currentCamSettings.distance or 5.0,
        currentCamSettings.heading or 25))

    CreateThread(function()
        while isAdjusting do
            local entity = captureVehicle
            if not entity or not DoesEntityExist(entity) then
                isAdjusting = false
                break
            end

            local valueChanged = false

            -- Vehicle rotation
            if IsControlPressed(0, Config.AdjustControls.rotateLeft) then
                adjustState.heading = (adjustState.heading - 1.0) % 360
                valueChanged = true
            end

            if IsControlPressed(0, Config.AdjustControls.rotateRight) then
                adjustState.heading = (adjustState.heading + 1.0) % 360
                valueChanged = true
            end

            -- Camera orbit
            if IsControlPressed(0, Config.AdjustControls.cameraLeft) then
                adjustState.cameraHeading = (adjustState.cameraHeading - 1.0) % 360
                valueChanged = true
            end

            if IsControlPressed(0, Config.AdjustControls.cameraRight) then
                adjustState.cameraHeading = (adjustState.cameraHeading + 1.0) % 360
                valueChanged = true
            end

            -- Z offset
            if IsControlPressed(0, Config.AdjustControls.moveUp) then
                adjustState.zOffset = adjustState.zOffset + 0.01
                valueChanged = true
            end

            if IsControlPressed(0, Config.AdjustControls.moveDown) then
                adjustState.zOffset = adjustState.zOffset - 0.01
                valueChanged = true
            end

            -- Distance
            if IsControlJustPressed(0, Config.AdjustControls.distanceIn) then
                adjustState.distance = adjustState.distance - 1.0
                valueChanged = true
            end

            if IsControlJustPressed(0, Config.AdjustControls.distanceOut) then
                adjustState.distance = adjustState.distance + 1.0
                valueChanged = true
            end

            -- Pitch
            if IsControlPressed(0, Config.AdjustControls.pitchUp) then
                adjustState.pitch = math.min(adjustState.pitch + 1.0, 89.0)
                valueChanged = true
            end

            if IsControlPressed(0, Config.AdjustControls.pitchDown) then
                adjustState.pitch = math.max(adjustState.pitch - 1.0, -89.0)
                valueChanged = true
            end

            if valueChanged then
                UpdateAdjustmentCamera(currentCamSettings, baseCameraHeading)
            end

            -- Confirm
            if IsControlJustPressed(0, Config.AdjustControls.confirm) then
                isAdjusting = false
                SendNUIMessage({ action = 'hideControls' })

                local finalDistance = (currentCamSettings.distance or 5.0) + adjustState.distance
                local finalZOffset = (currentCamSettings.zOffset or 0.0) + adjustState.zOffset
                local finalCameraHeading = (baseCameraHeading + adjustState.cameraHeading) % 360

                print(('[\'%s\'] = { fov = %.0f, zOffset = %.2f, distance = %.1f, heading = %.0f, vehicleHeading = %.0f, pitch = %.0f },'):format(
                    currentVehicleModel,
                    adjustState.fov,
                    finalZOffset,
                    finalDistance,
                    finalCameraHeading,
                    adjustState.heading,
                    adjustState.pitch))

                ShowNotification('Config printed to F8 console', 'success')
            end

            -- Cancel
            if IsControlJustPressed(0, Config.AdjustControls.cancel) then
                isAdjusting = false
                SendNUIMessage({ action = 'hideControls' })
                ShowNotification('Adjustment cancelled', 'info')
            end

            Wait(0)
        end

        CleanupStudio()
    end)
end, false)

CreateThread(function()
    while true do
        Wait(0)
        if isCapturing and not isAdjusting then
            if IsControlJustPressed(0, Config.AdjustControls.cancel) then
                isCapturing = false
                ShowNotification('Capture stopped', 'info')
                HideProgress()
            end
        else
            Wait(100)
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        CleanupStudio()
    end
end)
CreateThread(function()
    TriggerEvent('chat:addSuggestion', '/veh-c', 'Capture single vehicle image', {
        { name = 'model', help = 'Vehicle model name (e.g. adder)' }
    })

    TriggerEvent('chat:addSuggestion', '/veh-c-all', 'Capture all vehicles from in/vehicles.lua', {})

    TriggerEvent('chat:addSuggestion', '/veh-c-adjust', 'Adjust camera for a vehicle', {
        { name = 'model', help = 'Vehicle model name' }
    })
end)