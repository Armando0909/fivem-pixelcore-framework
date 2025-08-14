--[[
    Database
    Author: Armando Petrovici
]]

px.database = {}

local database = {
    collections = { 'users' },
    data = {},
    callbacks = {},
    nextId = {},

    init = function(self)
        for _, collection in ipairs(self.collections) do
            local filePath = 'database/' .. collection .. '.json'
            local fileData = LoadResourceFile(px.manifest.rsc, filePath)
            
            if fileData then
                local success, decoded = pcall(json.decode, fileData)
                if success and decoded then
                    self.data[collection] = decoded.documents or {}
                    self.nextId[collection] = decoded.nextId or 1
                else
                    self.data[collection] = {}
                    self.nextId[collection] = 1
                end
            else
                self.data[collection] = {}
                self.nextId[collection] = 1
                self:_saveCollection(collection)
            end
            
            px.manifest:debug(('[px.database] Collection %s loaded with %d documents'):format(
                collection, self:_countDocuments(collection)))
        end
        
        px.manifest:debug('[px.database] MongoDB-like database initialized')
    end,

    _generateId = function(self, collection)
        local id = self.nextId[collection]
        self.nextId[collection] = id + 1
        return tostring(id)
    end,

    _countDocuments = function(self, collection)
        if not self.data[collection] then return 0 end
        local count = 0
        for _ in pairs(self.data[collection]) do
            count = count + 1
        end
        return count
    end,

    _saveCollection = function(self, collection)
        if not self.data[collection] then return false end
        
        local saveData = {
            collection = collection,
            nextId = self.nextId[collection],
            documents = self.data[collection],
            lastModified = os.time()
        }
        
        local success = SaveResourceFile(px.manifest.rsc, 'database/' .. collection .. '.json', 
            json.encode(saveData, {indent = true}), -1)
        
        if success then
            px.manifest:debug(('[px.database] Collection %s saved successfully'):format(collection))
            return true
        else
            px.manifest:debug(('[px.database] ERROR: Failed to save collection %s'):format(collection))
            return false
        end
    end,

    _matchesQuery = function(self, document, query)
        if not query or not next(query) then return true end
        
        for key, value in pairs(query) do
            if key:sub(1, 1) == '$' then
                -- Handle MongoDB operators
                if not self:_handleOperator(document, key, value) then
                    return false
                end
            else
                if not self:_matchField(document, key, value) then
                    return false
                end
            end
        end
        return true
    end,

    _matchField = function(self, document, fieldPath, expectedValue)
        local current = document
        local parts = {}
        for part in fieldPath:gmatch("[^%.]+") do
            table.insert(parts, part)
        end
        
        for _, part in ipairs(parts) do
            if type(current) ~= 'table' or current[part] == nil then
                return false
            end
            current = current[part]
        end
        
        if type(expectedValue) == 'table' and expectedValue['$exists'] ~= nil then
            return expectedValue['$exists'] == (current ~= nil)
        end
        
        return current == expectedValue
    end,

    _handleOperator = function(self, document, operator, value)
        if operator == '$and' then
            for _, condition in ipairs(value) do
                if not self:_matchesQuery(document, condition) then
                    return false
                end
            end
            return true
        elseif operator == '$or' then
            for _, condition in ipairs(value) do
                if self:_matchesQuery(document, condition) then
                    return true
                end
            end
            return false
        elseif operator == '$not' then
            return not self:_matchesQuery(document, value)
        end
        return false
    end,

    _applyUpdate = function(self, document, updateDoc)
        for operator, fields in pairs(updateDoc) do
            if operator == '$set' then
                for field, value in pairs(fields) do
                    self:_setField(document, field, value)
                end
            elseif operator == '$unset' then
                for field, _ in pairs(fields) do
                    self:_unsetField(document, field)
                end
            elseif operator == '$inc' then
                for field, value in pairs(fields) do
                    local current = self:_getField(document, field) or 0
                    self:_setField(document, field, current + value)
                end
            elseif operator == '$push' then
                for field, value in pairs(fields) do
                    local current = self:_getField(document, field)
                    if type(current) ~= 'table' then
                        current = {}
                        self:_setField(document, field, current)
                    end
                    table.insert(current, value)
                end
            elseif operator == '$pull' then
                for field, value in pairs(fields) do
                    local current = self:_getField(document, field)
                    if type(current) == 'table' then
                        for i = #current, 1, -1 do
                            if current[i] == value then
                                table.remove(current, i)
                            end
                        end
                    end
                end
            end
        end
    end,

    _setField = function(self, document, fieldPath, value)
        local current = document
        local parts = {}
        for part in fieldPath:gmatch("[^%.]+") do
            table.insert(parts, part)
        end
        
        for i = 1, #parts - 1 do
            local part = parts[i]
            if type(current[part]) ~= 'table' then
                current[part] = {}
            end
            current = current[part]
        end
        
        current[parts[#parts]] = value
    end,

    _getField = function(self, document, fieldPath)
        local current = document
        for part in fieldPath:gmatch("[^%.]+") do
            if type(current) ~= 'table' or current[part] == nil then
                return nil
            end
            current = current[part]
        end
        return current
    end,

    _unsetField = function(self, document, fieldPath)
        local current = document
        local parts = {}
        for part in fieldPath:gmatch("[^%.]+") do
            table.insert(parts, part)
        end
        
        for i = 1, #parts - 1 do
            local part = parts[i]
            if type(current[part]) ~= 'table' then
                return
            end
            current = current[part]
        end
        
        current[parts[#parts]] = nil
    end,

    find = function(self, collection, query, options)
        if not self.data[collection] then
            px.manifest:debug(('[px.database] Collection %s does not exist'):format(collection))
            return {}
        end

        local results = {}
        local limit = options and options.limit
        local skip = options and options.skip or 0
        local count = 0
        local skipped = 0

        for id, document in pairs(self.data[collection]) do
            if self:_matchesQuery(document, query) then
                if skipped < skip then
                    skipped = skipped + 1
                else
                    results[id] = document
                    count = count + 1
                    if limit and count >= limit then
                        break
                    end
                end
            end
        end
        
        return results
    end,

    findOne = function(self, collection, query)
        if not self.data[collection] then
            px.manifest:debug(('[px.database] Collection %s does not exist'):format(collection))
            return nil
        end

        for id, document in pairs(self.data[collection]) do
            if self:_matchesQuery(document, query) then
                return document
            end
        end
        return nil
    end,

    findById = function(self, collection, id)
        if not self.data[collection] then return nil end
        return self.data[collection][tostring(id)]
    end,

    insertOne = function(self, collection, document)
        if not self.data[collection] then
            self.data[collection] = {}
            self.nextId[collection] = 1
        end

        local id = self:_generateId(collection)
        local docCopy = {}
        
        for key, value in pairs(document) do
            docCopy[key] = value
        end
        
        docCopy._id = id
        docCopy.createdAt = docCopy.createdAt or os.time()
        docCopy.updatedAt = os.time()
        
        self.data[collection][id] = docCopy
        self:_saveCollection(collection)
        
        px.manifest:debug(('[px.database] Document inserted into %s with ID: %s'):format(collection, id))
        return id
    end,

    insertMany = function(self, collection, documents)
        local insertedIds = {}
        for _, document in ipairs(documents) do
            local id = self:insertOne(collection, document)
            table.insert(insertedIds, id)
        end
        return insertedIds
    end,

    updateOne = function(self, collection, query, updateDoc)
        if not self.data[collection] then return false end

        for id, document in pairs(self.data[collection]) do
            if self:_matchesQuery(document, query) then
                self:_applyUpdate(document, updateDoc)
                document.updatedAt = os.time()
                self:_saveCollection(collection)
                px.manifest:debug(('[px.database] Document updated in %s with ID: %s'):format(collection, id))
                return true
            end
        end
        return false
    end,

    updateMany = function(self, collection, query, updateDoc)
        if not self.data[collection] then return 0 end

        local updatedCount = 0
        for id, document in pairs(self.data[collection]) do
            if self:_matchesQuery(document, query) then
                self:_applyUpdate(document, updateDoc)
                document.updatedAt = os.time()
                updatedCount = updatedCount + 1
            end
        end
        
        if updatedCount > 0 then
            self:_saveCollection(collection)
            px.manifest:debug(('[px.database] %d documents updated in %s'):format(updatedCount, collection))
        end
        
        return updatedCount
    end,

    deleteOne = function(self, collection, query)
        if not self.data[collection] then return false end

        for id, document in pairs(self.data[collection]) do
            if self:_matchesQuery(document, query) then
                self.data[collection][id] = nil
                self:_saveCollection(collection)
                px.manifest:debug(('[px.database] Document deleted from %s with ID: %s'):format(collection, id))
                return true
            end
        end
        return false
    end,

    deleteMany = function(self, collection, query)
        if not self.data[collection] then return 0 end

        local deletedCount = 0
        local toDelete = {}
        
        for id, document in pairs(self.data[collection]) do
            if self:_matchesQuery(document, query) then
                table.insert(toDelete, id)
            end
        end
        
        for _, id in ipairs(toDelete) do
            self.data[collection][id] = nil
            deletedCount = deletedCount + 1
        end
        
        if deletedCount > 0 then
            self:_saveCollection(collection)
            px.manifest:debug(('[px.database] %d documents deleted from %s'):format(deletedCount, collection))
        end
        
        return deletedCount
    end,

    countDocuments = function(self, collection, query)
        if not self.data[collection] then return 0 end
        
        local count = 0
        for _, document in pairs(self.data[collection]) do
            if self:_matchesQuery(document, query) then
                count = count + 1
            end
        end
        return count
    end,

    registerCallback = function(self, name, cb)
        self.callbacks[name] = cb
    end,

    triggerCallback = function(self, name, ...)
        if self.callbacks[name] then
            return self.callbacks[name](...)
        end
    end
}

CreateThread(function() 
    database:init() 
end)

local methods = {
    'find', 'findOne', 'findById', 'insertOne', 'insertMany', 
    'updateOne', 'updateMany', 'deleteOne', 'deleteMany', 'countDocuments',
    'registerCallback', 'triggerCallback'
}

for _, method in ipairs(methods) do
    exports(method, function(...)
        return database[method](database, ...)
    end)
end

px.database = database