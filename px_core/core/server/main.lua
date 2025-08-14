this = exports['px_core']
px = {}

px.manifest = {
    rsc = 'px_core',
    dev_mode = true,
    debug = function (self, message)
        if self.dev_mode then
            print(('^1[DEBUG] ^0%s'):format(message))
        end
    end
}