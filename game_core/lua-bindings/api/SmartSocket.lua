
--------------------------------
-- @module SmartSocket
-- @extend Ref
-- @parent_module cc

--------------------------------
-- 
-- @function [parent=#SmartSocket] GetRecv 
-- @param self
-- @param #lua_State tolua_S
-- @return int#int ret (return value: int)
        
--------------------------------
-- 
-- @function [parent=#SmartSocket] Disconnect 
-- @param self
-- @param #unsigned int id
-- @return SmartSocket#SmartSocket self (return value: cc.SmartSocket)
        
--------------------------------
-- 
-- @function [parent=#SmartSocket] loadRecvMateData 
-- @param self
-- @param #lua_State tolua_S
-- @return bool#bool ret (return value: bool)
        
--------------------------------
-- 
-- @function [parent=#SmartSocket] Stop 
-- @param self
-- @return SmartSocket#SmartSocket self (return value: cc.SmartSocket)
        
--------------------------------
-- 
-- @function [parent=#SmartSocket] Update 
-- @param self
-- @return SmartSocket#SmartSocket self (return value: cc.SmartSocket)
        
--------------------------------
-- 
-- @function [parent=#SmartSocket] Send 
-- @param self
-- @param #unsigned int netid
-- @param #unsigned int cmd
-- @param #lua_State tolua_S
-- @return bool#bool ret (return value: bool)
        
--------------------------------
-- 
-- @function [parent=#SmartSocket] Start 
-- @param self
-- @return SmartSocket#SmartSocket self (return value: cc.SmartSocket)
        
--------------------------------
-- 
-- @function [parent=#SmartSocket] ConnectAsyn 
-- @param self
-- @param #char ip
-- @param #int port
-- @param #unsigned long timeout
-- @return int#int ret (return value: int)
        
--------------------------------
-- 
-- @function [parent=#SmartSocket] Connect 
-- @param self
-- @param #char ip
-- @param #int port
-- @param #unsigned long timeout
-- @return int#int ret (return value: int)
        
--------------------------------
-- 
-- @function [parent=#SmartSocket] destroy 
-- @param self
-- @return SmartSocket#SmartSocket self (return value: cc.SmartSocket)
        
--------------------------------
-- 
-- @function [parent=#SmartSocket] loadSendMateData 
-- @param self
-- @param #lua_State tolua_S
-- @return bool#bool ret (return value: bool)
        
--------------------------------
-- 
-- @function [parent=#SmartSocket] DeleteMe 
-- @param self
-- @return SmartSocket#SmartSocket self (return value: cc.SmartSocket)
        
--------------------------------
-- 
-- @function [parent=#SmartSocket] getInstance 
-- @param self
-- @return SmartSocket#SmartSocket ret (return value: cc.SmartSocket)
        
return nil
