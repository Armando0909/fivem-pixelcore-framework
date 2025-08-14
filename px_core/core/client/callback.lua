local callbacks = {}
local callbackId = 0

function registerCallback(name, fn)
    callbacks[name] = fn
end

function triggerCallback(name, cb, ...)
    callbackId = callbackId + 1
    local currentId = callbackId
    
    callbacks['__callback_' .. currentId] = cb
    
    TriggerServerEvent('__callback:trigger', name, currentId, ...)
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
    local cb = callbacks[name]
    if cb then
        cb(nil, function(...)
            TriggerServerEvent('__callback:response', callbackId, ...)
        end, ...)
    end
end)

exports('registerCallback', registerCallback)
exports('triggerCallback', triggerCallback)