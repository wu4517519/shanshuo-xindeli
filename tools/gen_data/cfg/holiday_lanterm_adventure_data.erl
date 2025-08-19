
%%----------------------------------------------------
%% 元宵冒险数据配置文件
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_lanterm_adventure_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = holiday_lanterm_adventure_data
        ,lua_name = holiday_lanterm_adventure_data
        ,desc = "配置数据"
        ,source = "holiday_lanterm_adventure_data.xml"
        ,target = "holiday_lanterm_adventure_data.erl"
        ,inc = ["holiday_lanterm.hrl", "quest.hrl"]
        ,callback = [
            {{get_constant, "undefined"}, cb_fun, handle, {get_tuple, ["常量"], code, val}}
            ,{get, cb_fun, handle, {get_record, ["任务数据"], id, holiday_lanterm_adventure_data, all}}
            ,{get_quest_by_camp_id, cb_fun, handle, {tuple_type, ["任务数据"], camp_id, id}}
            ,{get_id, cb_fun, handle, {get_tuple, ["任务数据"], [f_id, s_id], id}}
        ]
        ,callback_cli = [
            {lanterm_adventure, cb_fun_lua, handle, {key_val, ["任务数据"], [camp_id, id],all}}
            ,{lanterm_adventure_task_list, cb_fun_lua, handle, {type_get_val, ["任务数据"], [camp_id, f_id, s_id], [id]}}
        ]
        ,sheet = [
            {["常量"], [
                #f_column{type = atom, name = code, desc = "标签", mod = all}
                ,#f_column{type = term, name = val, desc = "值", mod = all,val_cli="{}", add_list_sign = false}
                ,#f_column{type = bstr, name = desc, desc = "名字", mod = client}
            ]}
            ,{["任务数据"], [
                #f_column{type = int, name = camp_id, desc = "活动ID", mod = all}
                ,#f_column{type = int, name = id, desc = "任务ID", mod = all}
                ,#f_column{type = int, name = f_id, desc = "父ID", mod = all}
                ,#f_column{type = int, name = s_id, desc = "子ID", mod = all}
                ,#f_column{type = bstr, name = title, desc = "任务标题", mod = client}
                ,#f_column{type = bstr, name = desc, desc = "任务描述", mod = client}
                ,#f_column{type = int, name = ref_day, desc = "N日重置", mod = server}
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
                ,#f_column{type = term, name = award, desc = "奖励内容", mod = all}
                ,#f_column{type = int, name = source_id, desc = "任务跳转id", mod = client}
            ]}
        ]
    }.
