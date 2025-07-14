%%----------------------------------------------------
%% 新版战令（个人时间）
%%
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_new_war_order_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("new_war_order.hrl").

%% 请求新版战令任务信息
handle(28700, {}, Role) ->
    holiday_new_war_order:push_quest(Role),
    ok;

%% 提交任务
handle(28702, {Id}, Role) ->
    case holiday_new_war_order:commit_quest(Role, Id) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 等级任务展示
handle(28703, {}, Role) ->
    holiday_new_war_order:push_lev_reward(Role),
    ok;

%% 领取等级礼包
handle(28704, {Lev}, Role) ->
    case holiday_new_war_order:take_lev_reward(Role, Lev) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 进阶卡情况
handle(28706, {}, Role) ->
    holiday_new_war_order:push_gift(Role),
    ok;

%% 是否弹出提示框
handle(28707, {}, Role = #role{m_new_war_order = #m_new_war_order{period_day = PeriodDay}}) ->
    IsPop = var:get_var(Role, day, ?var_day_holiday_new_war_order_pop, ?true),
    NRole = var:set_var(Role, day, ?var_day_holiday_new_war_order_pop, ?false),
    {reply, {IsPop, PeriodDay}, NRole};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
