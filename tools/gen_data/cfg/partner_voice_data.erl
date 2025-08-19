
%%----------------------------------------------------
%% 语音配置文件
%% @author lwc
%%----------------------------------------------------
-module(partner_voice_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = partner_voice_data
        ,lua_name = partner_voice_data
        ,desc = "英雄语音"
        ,source = "partner_voice_data.xml"
        ,target = "partner_voice_data.erl"
        ,inc = ["common.hrl"]
        ,callback = [
           
        ]
        ,callback_cli = [
            {skin_info, cb_fun_lua, handle, {list_val, ["英雄语音"], [hero_bid], all}}
        ]
        ,callback_json = [
        ]
        ,sheet = [
            % {["常量配置"],[
            %     #f_column{type = term, name = key, desc = "常量标识", add_list_sign = false,mod = all}
            %     ,#f_column{type = term, name = val, desc = "常量值", add_list_sign = false,mod= all}
            %     ,#f_column{type = bstr, name = desc, desc = "描述", mod = client}
            % ]}
            {["英雄语音"], [
                #f_column{type = int, name = hero_bid, desc = "英雄bid", mod = client}
                ,#f_column{type = bstr, name = name, desc = "语音名称", mod = client}
                ,#f_column{type = bstr, name = content, desc = "语音内容", mod = client}
                ,#f_column{type = bstr, name = voice, desc = "播放语音", mod = client}
                ,#f_column{type = int, name = voice_time, desc = "语音长度", val = "0", mod = client}
                ,#f_column{type = bstr, name = pefix, desc = "语音位置", val = "", mod = client}
                ,#f_column{type = bstr, name = cv_name, desc = "cv名字", mod = client}
                ,#f_column{type = int, name = sort_index, desc = "排序", mod = client}
            ]}
        ]
    }.
