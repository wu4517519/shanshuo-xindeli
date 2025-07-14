%%----------------------------------------------------
%%  元宵活动
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_lanterm_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 请求元宵灯会基础信息
handle(24801, {}, Role) ->
    case holiday_lanterm_festival:info(Role) of
        {ok, AllNum, PushIds, NRole} ->
            {reply, {AllNum, PushIds}, NRole};
        _ -> ok
    end;

%% 元宵灯会奖池信息
handle(24802, {Id}, Role) ->
    case holiday_lanterm_festival:award_info(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason, 0, []}};
        {ok, Count, List} ->
            {reply, {?true, <<>>, Count, List}}
    end;

%% 元宵灯会抽奖
handle(24803, {Id}, Role) ->
    role:send_buff_begin(),
    case holiday_lanterm_festival:do_award(Role, Id) of
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NRole}
    end;

handle(24804, {}, Role) ->
    holiday_rule_make:push_base(Role),
    ok;

handle(24805, {}, Role) ->
    holiday_rule_make:push_lev_reward(Role),
    ok;

handle(24806, {Id}, Role) ->
    case holiday_rule_make:make(Role, Id) of
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

handle(24807, {Id}, Role) ->
    case holiday_rule_make:take_lev_reward(Role, Id) of
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

handle(24808, {}, Role) ->
    case holiday_rule_make:combat(Role) of
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

handle(24809, {}, Role) ->
    case holiday_rule_make:buy_count(Role) of
        {ok, NRole, NewCount} ->
            {reply, {?true, <<>>, NewCount}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg, 0}}
    end;

%% 元宵冒险任务信息
handle(24810, {}, Role) ->
    case holiday_lanterm_adventure:info(Role) of
        {ok, NRole, NewQuestList, CampId} ->
            {reply, {NewQuestList, CampId}, NRole};
        _ ->
            ok
    end;

%% 元宵冒险任务领取
handle(24812, {Id}, Role) ->
    case holiday_lanterm_adventure:finish(Role, Id) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Id}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Id}}
    end;

%% 元宵冒险1(Bid:93031)任务信息
handle(24813, {}, Role) ->
    case holiday_lanterm_adventure1:info(Role) of
        {ok, NRole, NewQuestList, CampId} ->
            {reply, {NewQuestList, CampId}, NRole};
        _ ->
            ok
    end;

%% 元宵冒险1(Bid:93031)任务领取
handle(24814, {Id}, Role) ->
    case holiday_lanterm_adventure1:finish(Role, Id) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Id}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Id}}
    end;

%% 元宵冒险2(Bid:93032)任务信息
handle(24815, {}, Role) ->
    case holiday_lanterm_adventure2:info(Role) of
        {ok, NRole, NewQuestList, CampId} ->
            {reply, {NewQuestList, CampId}, NRole};
        _ ->
            ok
    end;

%% 元宵冒险2(Bid:93032)任务领取
handle(24816, {Id}, Role) ->
    case holiday_lanterm_adventure2:finish(Role, Id) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Id}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Id}}
    end;

%% 元宵冒险3(Bid:93033)任务信息
handle(24817, {}, Role) ->
    case holiday_lanterm_adventure3:info(Role) of
        {ok, NRole, NewQuestList, CampId} ->
            {reply, {NewQuestList, CampId}, NRole};
        _ ->
            ok
    end;

%% 元宵冒险3(Bid:93033)任务领取
handle(24818, {Id}, Role) ->
    case holiday_lanterm_adventure3:finish(Role, Id) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Id}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Id}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
