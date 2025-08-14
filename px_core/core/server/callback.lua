local callbacks = {}
local callbackId = 0

function registerCallback(name, fn)
    callbacks[name] = fn
end

function triggerCallback(name, source, cb, ...)
    callbackId = callbackId + 1
    local currentId = callbackId
    
    callbacks['__callback_' .. currentId] = cb
    
    TriggerClientEvent('__callback:trigger', source, name, currentId, ...)
end

RegisterNetEvent('__callback:response')
AddEventHandler('__callback:response', function(callbackId, ...)
    local cb = callbacks['__callback_' .. callbackId]
    if cb then
        cb(...)
        callbacks['__callback_' .. callbackId] = nil
    end
end)

RegisterNetEvent('__callback:trigger')
AddEventHandler('__callback:trigger', function(name, callbackId, ...)
    local src = source
    local cb = callbacks[name]
    if cb then
        cb(src, function(...)
            TriggerClientEvent('__callback:response', src, callbackId, ...)
        end, ...)
    end
end)

exports('registerCallback', registerCallback)
exports('triggerCallback', triggerCallback)