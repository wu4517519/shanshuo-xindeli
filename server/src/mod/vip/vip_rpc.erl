%%----------------------------------------------------
% VIP／充值RPC
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(vip_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 获取充值信息
handle(16700, {}, Role) ->
    {reply, charge:cli_info(Role)};

%% 推送月卡信息
handle(16705, {}, Role) ->
    month_card:push(Role),
    ok;

%% 领取月卡奖励
handle(16706, {Id}, Role) ->
    case month_card:get_reward(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason, Id}};
        {ok, NRole} ->
            {reply, {?true, <<>>, Id}, NRole}
    end;

%% 月卡额外领取奖励情况
handle(16707, {}, Role) ->
    month_card:push_ext_reward(Role),
    ok;

%% VIP信息
handle(16708, {}, Role) ->
    case month_card:get_ext_reward(Role) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% VIP信息
handle(16710, {}, Role) ->
    vip:push(Role),
    ok;

%% VIP领取等级奖励
handle(16711, {Lev}, Role) ->
    case vip:lev_reward(Role, Lev) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 累充奖励信息
handle(16712, {}, Role) ->
    vip:push2(Role),
    ok;

%% 领取累充奖励
handle(16713, {_Id}, _Role) ->
    {reply, {?false, ?T("相关功能暂未开放，敬请期待"), []}};
%%    case vip:tired_charge(Role, Id) of
%%        {false, Reason, List} ->
%%            {reply, {?false, Reason, List}};
%%        {ok, NRole, List} ->
%%            {reply, {?true, <<>>, List}, NRole}
%%    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
