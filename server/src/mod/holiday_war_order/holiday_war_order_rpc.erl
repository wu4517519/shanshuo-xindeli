%%----------------------------------------------------
%%  战令
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(holiday_war_order_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("war_order.hrl").

%% 请求新七日活动信息
handle(25300, {}, Role) ->
    holiday_war_order:push_quest(Role),
    ok;

%% 提交任务
handle(25302, {Id}, Role) ->
    case holiday_war_order:commit_quest(Role, Id) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 等级任务展示
handle(25303, {}, Role) ->
    holiday_war_order:push_lev_reward(Role),
    ok;

%% 领取等级礼包
handle(25304, {Lev}, Role) ->
    case holiday_war_order:take_lev_reward(Role, Lev) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 等级任务展示
handle(25306, {}, Role) ->
    holiday_war_order:push_gift(Role),
    ok;

%% 购买等级礼包
handle(25307, {Lev}, Role) ->
    role:send_buff_begin(),
    case holiday_war_order:buy_ext_exp(Role, Lev) of
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg}};
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NRole}
    end;

%% 领取额外奖励
handle(25308, {}, Role) ->
    case holiday_war_order:take_ext_reward(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 是否弹出提示框
handle(25309, {}, Role = #role{m_war_order = #m_war_order{period_day = PeriodDay}}) ->
    IsPop = var:get_var(Role, day, ?var_day_holiday_war_order_pop, ?true),
    NRole = var:set_var(Role, day, ?var_day_holiday_war_order_pop, ?false),
    {reply, {IsPop, PeriodDay}, NRole};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
