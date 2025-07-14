%%----------------------------------------------------
%%  运营活动_女神试炼
%%
%% @author linguohui<576623536@qq.com>
%%----------------------------------------------------
-module(holiday_valentine_boss_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%%查询活动信息
handle(28800, {}, Role) ->
    holiday_valentine_boss:push(Role, 28800),
    ok;

%%挑战Boss
handle(28801, {Id, FormationType, PosInfo, Hallows}, Role) ->
    case holiday_valentine_boss:combat(Role, Id, FormationType, PosInfo, Hallows) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            {reply, {?false, Reason}};
        _ ->
            {reply, {?false, ?T("发起挑战失败")}}
    end;

%%购买挑战次数
handle(28803, {}, Role) ->
    role:send_buff_begin(),
    case holiday_valentine_boss:buy_time(Role) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("购买失败")}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
