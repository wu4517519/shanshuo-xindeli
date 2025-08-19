%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 09. 三月 2017 14:14
%%%-------------------------------------------------------------------
-module(mon_ai_data).

-export([cfg/0]).

-include("data_config.hrl").
-include("common.hrl").

cfg() ->
    #data_cfg{
        name = mon_ai_data
        ,lua_name = mon_ai_data
        ,desc = "怪物AI配置"
        ,source = "mon_ai_data.xml"
        ,target = "mon_ai_data.erl"
        ,inc = ["combat.hrl", "common.hrl"]
        ,callback = [
            {get_ai, cb_fun, handle, {record_type, ["怪物AI"], bid, mon_ai, all}}
        ]
        ,callback_cli = [
        ]
        ,sheet = [
            {["怪物AI"], [
                #f_column{type = int, name = bid, desc = "AI编号", mod = all}
                ,#f_column{type = bstr, name = name, desc = "NPC名称", mod = all}
                ,#f_column{type = int, name = ai, desc = "AI序列", mod = all}
                ,#f_column{type = kv, name = is_loop, desc = "是否重复", mod = all, kv_type = [{"1", true}, {"0", false}]}
                ,#f_column{type = term, name = condition, desc = "条件", mod = all}
                ,#f_column{type = int, name = rate, desc = "行为概率", mod = all}
                ,#f_column{type = kv, name = skill_target, desc = "技能目标", mod = all, kv_type = [{"条件适配", true}]}
                ,#f_column{type = int, name = skill_id, desc = "技能ID", mod = all}
                ,#f_column{type = kv, name = talk_target, desc = "说话对象", mod = all, kv_type = [{"目标",target},{"自身", actor}]}
                ,#f_column{type = bstr, name = talk_content, desc = "说话内容", mod = all}
            ]}

        ]
    }.
