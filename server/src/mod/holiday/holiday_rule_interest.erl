%%----------------------------------------------------
%% 趣味类活动
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(holiday_rule_interest).
-export([
    qry/2
    , take/4
    , fire/3
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("gain.hrl").
-include("trigger.hrl").

%% @doc 事件触发处理
-spec fire(Bid::integer(), #role{}, tuple()) -> {ok, #role{}}.
fire(Holiday, Role, _Evt) ->
    ?ERR("角色[~ts]处理活动~w失败:~w", [Role#role.name, Holiday, _Evt]),
    {ok, Role}.

%% @doc 查询活动数据
-spec qry(#holiday{}, #role{}) -> {error, bitstring()} | tuple().
qry(#holiday{bid = Bid}, Role) ->
    ?ERR("[~ts]查询未处理的活动[Bid:~w]", [Role#role.name, Bid]),
    {error, not_found}.

%% @doc 领取奖励
-spec take(#holiday{}, #role{}, pos_integer(), pos_integer()) -> {error, bitstring()} | {ok, bitstring(), #role{}}.
take(#holiday{bid = Bid}, Role, Aim, Arg) ->
    ?ERR("[~ts]无法领取奖励[Bid:~w][Aim:~w][Arg:~w]", [Role#role.name, Bid, Aim, Arg]),
    {error, <<>>}.
