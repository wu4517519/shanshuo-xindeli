%%----------------------------------------------------
%%  圣夜奇境Boss
%%
%% @author linguohui
%%----------------------------------------------------
-module(monopoly_dungeons_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%%圣夜奇境信息
handle(27500, {Id}, Role) ->
    monopoly_dungeons:push(Role, 27500, Id),
    ok;

%%挑战Boss
handle(27501, {StageId, BossId, FormationType, PosInfo, Hallows}, Role) ->
    role:send_buff_begin(),
    case monopoly_dungeons:combat(StageId, BossId, FormationType, PosInfo, Hallows, Role) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("发起战斗失败")}}
    end;

%%查看个人排行榜
handle(27502, {StageId}, Role) ->
    monopoly_dungeons:push(Role, 27502, StageId),
    ok;

%%查看公会排行榜
handle(27503, {StageId, Flag}, Role) ->
    monopoly_dungeons_guild_rank:push(Role, 27503, {StageId, Flag}),
    ok;

%%获得buff数据
handle(27504, {}, Role) ->
    monopoly_dungeons:push(Role, 27504),
    ok;

%%boss击败数
handle(27505, {}, Role) ->
    monopoly_dungeons:push(Role, 27505),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
