-- 客户端协议打包解析描述文件(此文件工具生成 切勿手动修改)
local Proto = Proto or {}

-- 发送打包协议
Proto.send = {
{{lua_send}}
}

-- 接收解包协议
Proto.recv = {
{{lua_recv}}
}

return Proto
