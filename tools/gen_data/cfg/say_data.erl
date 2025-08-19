%%----------------------------------------------------
%% 数据配置文件
%% @author liwl
%%----------------------------------------------------
-module(say_data).
-export([cfg/0, get/1]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = say_data
        ,lua_name = say_data
        ,desc = "聊天框数据"
        ,source = "say_data.xml"
        ,target = "say_data.erl"
        ,inc = ["say.hrl"]
        ,callback = [
            {get, cb_fun, handle, {get_record, ["聊天框数据"], base_id, say_frame_data, all}}
            , {const, cb_fun, handle, {get_fun, ["常量"], "const(~ts) -> ~ts; %% ~ts", [label, val, desc]}}
        ]
        ,callback_cli = [
           {say_frame, cb_fun_lua, handle, {key_val, ["聊天框数据"], [base_id], all}}
           ,{const, cb_fun_lua, handle, {key_val, ["常量"], label, [val, desc]}}
        ]
        ,sheet = [
            {["聊天框数据"],
             [
              #f_column{desc = "基础Id", type = int, name = base_id, primary = true, mod = all}
              , #f_column{desc = "名称", type = bstr, name = name, mod = all}
              , #f_column{desc = "组", type = int, name = group, mod = all}
              , #f_column{desc = "激活所需物品", type = term, name = loss,val_cli="{}", width = 250, comment = "[{道具Id, 数量}]", add_list_sign = false, mod = all}
              , #f_column{desc = "描述", type = bstr, name = desc, mod = client}
              , #f_column{desc = "时效叠加类型", type = kv, kv_type = {?MODULE, get, [overlap]}, name = overlap}
              , #f_column{desc = "时效类型", type = kv, kv_type = item_expire, name = expire_type}
              , #f_column{desc = "过期时间", type = term, name = expire_time,
                  comment = "分钟填1以上的数字\n日期型填{{2012, 1, 1}, {12, 0, 0}}",val_cli=0,
                  add_list_sign = false,
                  valid_list = [integer | {{integer, integer, integer}, {integer, integer, integer}}], mod = all
               }
              , #f_column{desc = "面板激活", type = kv, kv_type = bool, name = is_panel, mod = all}
              , #f_column{desc = "是否显示", type = kv, kv_type = bool, name = is_show, comment = "是否在面板中显示", mod = client}
              , #f_column{desc = "资源ID", type = int, name = res_id, mod = client}
              , #f_column{desc = "聊天字体颜色", type = int, name = color, mod = client}
              , #f_column{desc = "X轴拉伸", type = int, name = offx, mod = client}
              , #f_column{desc = "Y轴拉伸", type = int, name = offy, mod = client}
              , #f_column{desc = "属性", type = term, name = attr, width = 360, mod = all}
             ]
            }
           , {["常量"], [
                #f_column{type = atom, name = label, desc = "标志", mod = all}
                , #f_column{type = term, name = val, desc = "值", mod = all, add_list_sign = false}
                , #f_column{type = bstr, name = desc, desc = "描述", mod = client}
            ]}
        ]
    }.

get(overlap) ->
    [
     {"替换", 0}
     , {"累加", 1}
    ];
get(_) ->
    [].
