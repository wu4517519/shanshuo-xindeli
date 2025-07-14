%%----------------------------------------------------
%%  英灵武神殿
%%
%% @author linguohui<576623536@qq.com>
%%----------------------------------------------------
-module(holiday_practise_tower_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%%查看活动信息
handle(29100, {}, Role) ->
    holiday_practise_tower_lib:push(Role, 29100),
    ok;

%%挑战Boss
handle(29101, {Id, FormationType, PosInfo, Hallows}, Role) ->
    case holiday_practise_tower_lib:combat(Role, Id, FormationType, PosInfo, Hallows) of
        {ok, NewRole} ->
            {reply, {?true, ?T("发起挑战成功")}, NewRole};
        {false, Reason} ->
            {reply, {?false, Reason}};
        _ ->
            {reply, {?false, ?T("发起挑战失败")}}
    end;

%%重新挑战
handle(29103, {}, Role) ->
    case holiday_practise_tower_lib:reset(Role) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            {reply, {?false, Reason}};
        _ ->
            {reply, {?false, ?T("重新挑战失败")}}
    end;

%%购买挑战次数
handle(29104, {}, Role) ->
    role:send_buff_begin(),
    case holiday_practise_tower_lib:buy_time(Role) of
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

%%查看排行榜信息
handle(29105, {}, Role) ->
    holiday_practise_tower_lib:push(Role, 29105),
    ok;

%%上报日志
handle(29107, {Type}, Role) ->
    NewRole = holiday_practise_tower_lib:log(Role, Type),
    {ok, NewRole};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
