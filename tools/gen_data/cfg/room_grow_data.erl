%%----------------------------------------------------
%% 角色个人空间成长之路
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(room_grow_data).
-export([cfg/0, get/1]).
-include("data_config.hrl").

cfg() ->
    #data_cfg{
        name = room_grow_data
        ,lua_name = room_grow_data
        ,desc = "个人空间成长之路数据"
        ,splitv = 2
        ,source = "room_grow_data.xml"
        ,target = "room_grow_data.erl"
        ,inc = ["common.hrl", "quest.hrl", "gain.hrl", "condition.hrl"]
        ,callback = [
            {{get_const, undefined}, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~ts) -> ~ts; %% ~ts", [key, val, desc]}}
            ,{list, cb_fun, handle, {list, ["成长之路任务数据"]}}
            ,{get, cb_fun, handle, {get_record, ["成长之路任务数据"], id, quest_data, [id, progress]}}
            ,{get_group, cb_fun, handle, {get_tuple, ["成长之路任务数据"], id, [group, group_pro]}}
            ,{get_id_by_group, cb_fun, handle, {tuple_type, ["成长之路任务数据"], group, [id, group_pro]}}
            ,{get_rand_id, cb_fun, handle, {get_tuple, ["成长之路任务数据"], id, rand_id}}
            ,{{get_is_repeat, "0"}, cb_fun, handle, {get_tuple, ["成长之路任务数据"], id, is_repeat}}
            ,{get_rand_list, cb_fun, handle, {tuple_type, ["成长之路描述"], rand_id, id}}
            ,{get_vals, cb_fun, handle, {get_list, ["成长之路记录数据"], id, [val1, val2, val3, val4]}}
            ,{get_carnival_ids, cb_fun, handle, {list, ["嘉年华配置"]}}
        ]
        ,callback_cli = [
            {const, cb_fun_lua, handle, {key_val, ["常量配置"], [key], all}}
            ,{growth_way_desc, cb_fun_lua, handle, {val_str, ["成长之路描述"], id, [desc]}}
            ,{carnival, cb_fun_lua, handle, {key_val, ["嘉年华配置"], [id], star}}
        ]
        ,callback_json = [
        ]
        ,sheet = [
            {["成长之路任务数据"], [
                #f_column{type = int, primary = true, name = id, desc = "唯一ID", mod = all}
                ,#f_column{type = int, name = group, desc = "组ID", mod = all}
                ,#f_column{type = int, name = group_pro, desc = "组内权重", mod = all}
                ,#f_column{type = int,  name = rand_id, desc = "记录随机库", mod = all}
                ,#f_column{desc = "任务要求", type = func, name = progress, width = 360, spilt_str = ";", type_func = {quest_data, progress},
                    fields = [
                        #f_column{desc = "服务端事件", type = term, name = label, add_list_sign = false}
                        , #f_column{desc = "客户端标签", type = str, name = cli_label, mod = client}
                        , #f_column{desc = "目标值", type = int, name = target, mod = all}
                        , #f_column{desc = "目标需求值", type = int, name = target_val, mod = all}
                        , #f_column{desc = "服务端附加参数", type = term, name = param, add_list_sign = false}
                        , #f_column{desc = "客户端附加参数", type = term, name = param, add_list_sign = false, mod = client}
                    ],
                    valid_list = [
                        {atom, integer, integer},
                        {atom, integer, integer, term},
                        {atom, atom, integer, integer, term}
                    ],
                    comment = "{事件标签, 目标值, 目标需求值, 附加参数} 或 {服务端事件标签, 服务端事件标签, 目标值, 目标需求值, 附加参数}\n"
                    "事件标签/服务端事件标签/客户端事件标签：英文字符串；\n"
                    "目标值：整数\n"
                    "目标需求值：整数\n"
                    "附加参数需要用“[]”包括，其中每一项需要用“{}”包括：[{monitor}, {type, 1}]\n"
                    "多个任务目标用“;”（分号）分隔，例如: {evt_get_item, 10001, 1, [{monitor}]};{evt_use_item, 10001, 1, [{type, 1}]}",
                    mod = all
                }
                ,#f_column{type = int,  name = is_repeat, desc = "是否重复记录", mod = all}
            ]}
            ,{["成长之路记录数据"],[
                #f_column{type = int, name = id, desc = "记录id", mod = server}
                ,#f_column{type = atom, name = val1, desc = "记录对象1", val = "undefined", mod = server}
                ,#f_column{type = atom, name = val2, desc = "记录对象2", val = "undefined", mod = server}
                ,#f_column{type = atom, name = val3, desc = "记录对象3", val = "undefined", mod = server}
                ,#f_column{type = atom, name = val4, desc = "记录对象4", val = "undefined", mod = server}
            ]}
            ,{["成长之路描述"],[
                #f_column{type = int, name = rand_id, desc = "记录随机库", mod = server}
                ,#f_column{type = int, name = id, desc = "记录id", mod = server}
                ,#f_column{type = bstr, name = desc, desc = "描述", mod = client}
            ]}
            ,{["常量配置"],[
                #f_column{type = term, name = key, desc = "常量标识", add_list_sign = false,mod = all}
                ,#f_column{type = term, name = val, desc = "常量值", add_list_sign = false,mod= all}
                ,#f_column{type = bstr, name = desc, desc = "描述", mod = client}
            ]}
            ,{["嘉年华配置"],[
                #f_column{type = int, name = id, desc = "记录ID", mod = all}
                ,#f_column{type = int, name = star, desc = "伙伴星级", mod = all}
            ]}
        ]
    }.

get(type) ->
    [
        {"默认类型", 0}
        ,{"PVP", 1}
        ,{"特殊", 2}
        ,{"常规战斗", 3}
    ].