%%----------------------------------------------------
%% 数据配置文件
%% @author linguohui
%%----------------------------------------------------
-module(ios_mark_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").


cfg() ->
    #data_cfg{
        name = ios_mark_data
        ,lua_name = ios_mark_data
        ,js_name = ios_mark_data
        ,desc = "配置数据"
        ,source = "ios_mark_data.xml"
        ,target = "ios_mark_data.erl"
        ,splitv = 1
        ,head_rows = 1
        ,inc = ["common.hrl", "ios_mark.hrl", "gain.hrl", "quest.hrl"]
        ,callback = [
            {{get_const, undefined}, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~ts) -> ~ts; %% ~ts", [key, val, desc]}}
            ,{{get_quest, undefined}, cb_fun, handle, {get_record, ["触发任务"], id, ios_mark_data, all}}
            ,{get_quest_list, cb_fun, handle, {record_list, ["触发任务"], ios_mark_data, all}}
        ]
        ,callback_cli = [
        ]
        ,sheet = [
            {["常量配置"], [
                    #f_column{type = atom, name = key, desc = "键", primary = true, mod = all}
                    ,#f_column{type = term, name = val, desc = "值", add_list_sign=false, mod = all}
                    ,#f_column{type = str, name = desc, desc = "描述", mod = all}
                ]}
            ,{["触发任务"], [
                #f_column{type = int, name = id, desc = "ID", mod = all}
                ,#f_column{type = kv, kv_type = quest_type, name = quest_type, desc = "任务类型", val = "9", mod = all}
                , #f_column{desc = "达成条件", type = func, name = progress, width = 360, spilt_str = ";", type_func = {quest_data, progress},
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
            ]}
        ]
    }.
