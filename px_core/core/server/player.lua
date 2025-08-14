--[[
    Player Base
    Author: Armando
]]

local player = {
    queue = 0,
    maxPlayers = GetConvarInt('sv_maxclients', 32),
    users = {},
    usersBySource = {},
    
    init = function(self)
        self:connect_player()
        self:player_disconnect()
        self:on_client_join()
        self:load_existing_players()
        self:onResourceStop()
        px.manifest:debug('[px.connecting] Sistemul de conectare PixelCore a fost inițializat')
    end,

    getUserId = function(self, src)
        return self.usersBySource[src]
    end,

    getUser = function(self, src)
        local userId = self:getUserId(src)
        if userId then
            return self.users[userId]
        end
        return nil
    end,

    on_client_join = function(self)
        this:registerCallback('px:onClientJoin', function(src, cb)
            if not src then 
                cb(false, nil)
                return 
            end
            
            local user = self:getUser(src)
            if not user then 
                cb(false, nil)
                return 
            end

            cb(true, user.metadata)
        end)
    end,

    player_disconnect = function(self)
        AddEventHandler('playerDropped', function(reason)
            local src = source
            local userId = self:getUserId(src)
            
            if userId then
                local user = self.users[userId]
                px.manifest:debug(('[px.connecting] Jucătorul %s (ID: %d) s-a deconectat: %s'):format(user.name or 'Unknown', userId, reason))
                
                local position = GetEntityCoords(GetPlayerPed(src))
                local success = self:saveUserData(src, {
                    ['metadata.position'] = {
                        x = position.x,
                        y = position.y,
                        z = position.z,
                        heading = GetEntityHeading(GetPlayerPed(src))
                    },
                    isOnline = false
                })
                
                if success then
                    px.manifest:debug(('[px.connecting] Datele jucătorului %s (ID: %d) au fost salvate la deconectare'):format(user.name or 'Unknown', userId))
                else
                    px.manifest:debug(('[px.connecting] EROARE: Nu s-au putut salva datele jucătorului %s (ID: %d) la deconectare'):format(user.name or 'Unknown', userId))
                end
                
                self.usersBySource[src] = nil
                self.users[userId] = nil
            end
            
            self.queue = math.max(0, self.queue - 1)
        end)
    end,

    onResourceStop = function(self)
        AddEventHandler('onResourceStop', function(rsc)
            if rsc ~= GetCurrentResourceName() then return end
            for _, src in pairs(GetPlayers()) do
                src = tonumber(src)
                local userId = self:getUserId(src)
                if userId then
                    local position = GetEntityCoords(GetPlayerPed(src))
                    local success = self:saveUserData(src, {
                        ['metadata.position'] = {
                            x = position.x,
                            y = position.y,
                            z = position.z,
                            heading = GetEntityHeading(GetPlayerPed(src))
                        },
                        isOnline = false
                    })
                    
                    if success then
                        px.manifest:debug(('[px.connecting] Datele jucătorului %s (ID: %d) au fost salvate la oprirea resursei'):format(self.users[userId].name or 'Unknown', userId))
                    else
                        px.manifest:debug(('[px.connecting] EROARE: Nu s-au putut salva datele jucătorului %s (ID: %d) la oprirea resursei'):format(self.users[userId].name or 'Unknown', userId))
                    end
                end
            end
        end)
    end,

    connect_player = function(self)
        AddEventHandler('playerConnecting', function(name, setMessage, deferrals)
            deferrals.defer()
            local src = source
            local identifiers = GetPlayerIdentifiers(src)
            
            if not name or name == '' then
                deferrals.done('Nume invalid. Te rugăm să setezi un nume valid.')
                return
            end
            
            if not identifiers or #identifiers == 0 then
                deferrals.done('Nu s-au putut obține identificatorii jucătorului.')
                return
            end
            
            px.manifest:debug(('[px.connecting] Jucător se conectează: %s'):format(name))
            
            local currentPlayers = #GetPlayers()
            if currentPlayers >= self.maxPlayers then
                deferrals.done('Serverul este plin. Te rugăm să încerci mai târziu.')
                return
            end
            
            local queueTime = math.min(self.queue + 1, 5)
            self.queue = self.queue + 1
            
            deferrals.update('🔍 Verificăm datele tale...')
            
            local success, user = self:check_player(src, name, identifiers, deferrals)
            if not success then
                self.queue = math.max(0, self.queue - 1)
                return
            end
            
            for i = queueTime, 1, -1 do
                deferrals.update(('🔄 Bine ai venit pe PixelCore!\n⏱️ Te conectezi în %d secunde...'):format(i))
                Wait(1000)
            end
            
            self.queue = math.max(0, self.queue - 1)
            
            deferrals.update('🎮 Te conectezi la PixelCore...')
            deferrals.done()
        end)
    end,

    check_player = function(self, src, name, identifiers, deferrals)
        local query = {}
        for _, identifier in ipairs(identifiers) do
            if string.find(identifier, 'steam:') or string.find(identifier, 'license:') then
                query['identifiers.' .. identifier] = true
                break
            end
        end
        
        if not next(query) then
            if deferrals then
                deferrals.done('❌ Nu s-a găsit un identificator valid.')
            end
            return false, nil
        end
        
        local existingUser = px.database:findOne('users', query)
        
        if existingUser then
            px.manifest:debug(('[px.connecting] Utilizator existent găsit: %s (ID: %s)'):format(
                existingUser.name, existingUser._id))
            
            local updateData = {
                name = name,
                lastLogin = os.time(),
                isOnline = true
            }
            
            local success = px.database:updateOne('users', {_id = existingUser._id}, {['$set'] = updateData})
            if not success then
                px.manifest:debug(('[px.connecting] EROARE: Nu s-a putut actualiza utilizatorul %s (ID: %s)'):format(name, existingUser._id))
                if deferrals then
                    deferrals.done('❌ Eroare la actualizarea datelor. Te rugăm să încerci din nou.')
                end
                return false, nil
            end
            
            existingUser.name = name
            existingUser.lastLogin = os.time()
            existingUser.isOnline = true
            
            self.users[existingUser._id] = existingUser
            self.usersBySource[src] = existingUser._id
            
            if deferrals then
                deferrals.update(('👋 Bine ai revenit, %s!\n🔄 Pregătim totul pentru tine...'):format(name))
            end
            
            return true, existingUser
        else
            px.manifest:debug(('[px.connecting] Creez utilizator nou: %s'):format(name))
            if deferrals then
                deferrals.update('✨ Ești nou pe PixelCore!\n🔧 Îți creez contul...')
            end

            local identifierObj = {}
            for _, identifier in ipairs(identifiers) do
                identifierObj[identifier] = true
            end

            local userData = {
                name = name,
                identifiers = identifierObj,
                isNew = true,
                isOnline = true,
                createdAt = os.time(),
                lastLogin = os.time(),
                metadata = {
                    position = { 
                        x = -1631.8681640625, 
                        y = 183.2043914794922, 
                        z = 61.2945556640625, 
                        heading = 289.13385009765625 
                    }
                },
                stats = {
                    playtime = 0,
                    money = 5000,
                    bank = 25000
                },
                jobs = {
                    current = 'unemployed',
                    grade = 0
                }
            }
            
            local insertedId = px.database:insertOne('users', userData)
            
            if insertedId then
                userData._id = insertedId
                self.users[insertedId] = userData
                self.usersBySource[src] = insertedId
                
                px.manifest:debug(('[px.connecting] Utilizator nou creat cu succes: %s (ID: %s)'):format(name, insertedId))
                if deferrals then
                    deferrals.update(('🎉 Bine ai venit pe PixelCore, %s!\n🔄 Finalizăm procesul...'):format(name))
                end
                
                return true, userData
            else
                px.manifest:debug(('[px.connecting] EROARE: Nu s-a putut crea utilizatorul %s'):format(name))
                if deferrals then
                    deferrals.done('❌ Eroare la crearea contului. Te rugăm să încerci din nou.')
                end
                return false, nil
            end
        end
    end,

    load_existing_players = function(self)
        for _, src in pairs(GetPlayers()) do
            local identifiers = GetPlayerIdentifiers(src)
            local name = GetPlayerName(src)
            
            if identifiers and #identifiers > 0 and name then
                self:check_player(tonumber(src), name, identifiers, nil)
            end
        end
    end,

    saveUserData = function(self, src, data)
        local userId = self:getUserId(src)
        if not userId then
            px.manifest:debug('[px.connecting] EROARE: Nu s-a găsit userId pentru sursa ' .. tostring(src))
            return false
        end
        
        for key, value in pairs(data) do
            if key:find('%.') then
                local parts = {}
                for part in key:gmatch("[^%.]+") do
                    table.insert(parts, part)
                end
                local current = self.users[userId]
                for i = 1, #parts - 1 do
                    current = current[parts[i]]
                end
                current[parts[#parts]] = value
            else
                self.users[userId][key] = value
            end
        end
        
        local success = px.database:updateOne('users', {_id = userId}, {['$set'] = data})
        if not success then
            px.manifest:debug('[px.connecting] EROARE: Nu s-a putut actualiza baza de date pentru userId ' .. tostring(userId))
            return false
        end
        return true
    end,

    saveUserPosition = function(self, src, coords)
        return self:saveUserData(src, {
            ['metadata.position'] = {
                x = coords.x,
                y = coords.y,
                z = coords.z,
                heading = coords.heading or 0.0
            }
        })
    end
}

CreateThread(function()
    player:init()
end)

exports('getUser', function(src)
    return player:getUser(src)
end)

exports('getUserId', function(src)
    return player:getUserId(src)
end)

exports('updateUserData', function(src, data)
    return player:saveUserData(src, data)
end)

exports('saveUserPosition', function(src, coords)
    return player:saveUserPosition(src, coords)
end)

px.player = player