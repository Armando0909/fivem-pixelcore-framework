local mp = {}
this = exports['px_core']

_G = {}
_G.ped = PlayerPedId()

CreateThread(function ()
    while true do
        _G.ped = PlayerPedId()
        Wait(3000)
    end
end)

--============================
-- PLAYER SPAWN
--============================

local playerSpawn = {
    load_player = function (self)
       
        DoScreenFadeOut(1000)
        while not IsScreenFadedOut() do Wait(10) end

        DisplayRadar(false)
        ShutdownLoadingScreenNui()
        ShutdownLoadingScreen()
        SwitchInPlayer(_G.ped)


        this:triggerCallback('px:onClientJoin', function (ok, metadata)
            if not ok then return end


            SetEntityCoords(_G.ped, metadata.position.x, metadata.position.y, metadata.position.z)
            SetEntityHeading(_G.ped, metadata.position.heading)

            Wait(1000)

            DoScreenFadeIn(1000)

            while not IsScreenFadedIn() do Wait(10) end

            SetEntityCollision(_G.ped, true, true)
            FreezeEntityPosition(_G.ped, false)
            SetEntityInvincible(_G.ped, false)
    
            SetEntityVisible(_G.ped, false, 0)
            DoScreenFadeIn(500)
            NetworkSetFriendlyFireOption(true)
    
            SetEntityVisible(_G.ped, true, 0)
            FreezeEntityPosition(_G.ped, false)

            DisplayRadar(true)
            mp.characterCreation.setGender(0)
        end)
    end
}

CreateThread(function ()
    playerSpawn:load_player()
end)

mp.characterCreation = {}

mp.characterCreation.gender = 0
mp.characterCreation.skinColor = 0
mp.characterCreation.appearances = {
    faceFather = 0,
    faceMother = 0,
    skinFather = 0,
    skinMother = 0,
    faceMix = 0.5,
    skinMix = 0.5,
    hairStyle = 0,
    hairColor = 0,
    hairHighlight = 0,
    eyeColor = 0,
    facialHair = 0,
    facialHairColor = 0,
    eyebrows = 0,
    eyebrowColor = 0
}

function mp.characterCreation.setGender(gender)
    if not gender then return end
    
    mp.characterCreation.gender = gender
    
    local model = ""
    if gender == 0 then
        model = "mp_m_freemode_01" -- Male
    else
        model = "mp_f_freemode_01" -- Female
    end
    
    RequestModel(GetHashKey(model))
    while not HasModelLoaded(GetHashKey(model)) do
        Wait(1)
    end
    
    SetPlayerModel(PlayerId(), GetHashKey(model))
    SetModelAsNoLongerNeeded(GetHashKey(model))
    
    mp.characterCreation.applyDefaultAppearance()
end

function mp.characterCreation.applyDefaultAppearance()
    local playerPed = PlayerPedId()
    
    ClearPedDecorations(playerPed)
    ClearAllPedProps(playerPed)
    
    if mp.characterCreation.gender == 0 then -- Male
        mp.characterCreation.appearances.faceFather = 0  -- White father face
        mp.characterCreation.appearances.faceMother = 1  -- White mother face
        mp.characterCreation.appearances.skinFather = 0  -- White skin tone father
        mp.characterCreation.appearances.skinMother = 1  -- White skin tone mother
        mp.characterCreation.appearances.hairStyle = 3   -- Default male hairstyle
    else
        mp.characterCreation.appearances.faceFather = 0  -- White father face
        mp.characterCreation.appearances.faceMother = 1  -- White mother face  
        mp.characterCreation.appearances.skinFather = 0  -- White skin tone father
        mp.characterCreation.appearances.skinMother = 1  -- White skin tone mother
        mp.characterCreation.appearances.hairStyle = 4   -- Default female hairstyle
    end
    
    SetPedHeadBlendData(
        playerPed,
        mp.characterCreation.appearances.faceFather, 
        mp.characterCreation.appearances.faceMother, 
        0, -- (unused in GTA V)
        mp.characterCreation.appearances.skinFather, 
        mp.characterCreation.appearances.skinMother, 
        0, -- (unused in GTA V)
        mp.characterCreation.appearances.faceMix, 
        mp.characterCreation.appearances.skinMix, 
        0, -- (unused in GTA V)
        false -- Don't inherit
    )
    
    -- Set hair style and color
    SetPedComponentVariation(playerPed, 2, mp.characterCreation.appearances.hairStyle, 0, 2)
    SetPedHairColor(playerPed, mp.characterCreation.appearances.hairColor, mp.characterCreation.appearances.hairHighlight)
    
    -- Set eye color
    SetPedEyeColor(playerPed, mp.characterCreation.appearances.eyeColor)
    
    -- Set facial hair (for males)
    if mp.characterCreation.gender == 0 then
        SetPedHeadOverlay(playerPed, 1, mp.characterCreation.appearances.facialHair, 1.0)
        SetPedHeadOverlayColor(playerPed, 1, 1, mp.characterCreation.appearances.facialHairColor, 0)
    end
    
    -- Set eyebrows
    SetPedHeadOverlay(playerPed, 2, mp.characterCreation.appearances.eyebrows, 1.0)
    SetPedHeadOverlayColor(playerPed, 2, 1, mp.characterCreation.appearances.eyebrowColor, 0)
    
    -- Default clothing
    if mp.characterCreation.gender == 0 then -- Male
        SetPedComponentVariation(playerPed, 3, 0, 0, 2)   -- Torso
        SetPedComponentVariation(playerPed, 4, 0, 0, 2)   -- Legs
        SetPedComponentVariation(playerPed, 6, 1, 0, 2)   -- Shoes
        SetPedComponentVariation(playerPed, 8, 15, 0, 2)  -- Undershirt
        SetPedComponentVariation(playerPed, 11, 0, 0, 2)  -- Top
    else -- Female
        SetPedComponentVariation(playerPed, 3, 0, 0, 2)   -- Torso
        SetPedComponentVariation(playerPed, 4, 0, 0, 2)   -- Legs
        SetPedComponentVariation(playerPed, 6, 1, 0, 2)   -- Shoes
        SetPedComponentVariation(playerPed, 8, 15, 0, 2)  -- Undershirt
        SetPedComponentVariation(playerPed, 11, 0, 0, 2)  -- Top
    end
end