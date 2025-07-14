%%----------------------------------------------------
%%  众神战场rpc
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(zs_war_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 报名
handle(21401, {}, Role) ->
    case zs_war:sign(Role) of 
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {ok, NRole}
    end;

%% @doc 报名状态
handle(21403, {}, #role{id = RoleId}) ->
%%    zs_war_mgr:info({sign_status, RoleId, get('@conn_pid')}),
    ok;

%% 请求战斗内信息
handle(21410, {}, #role{id = RoleId, pid = RolePid}) ->
%%    zs_war_zone:info(RoleId, {push_info, RoleId, RolePid}),
    ok;

%% 使用技能
handle(21421, {SId}, Role) ->
    case zs_war:use_skill(Role, SId) of 
        {false, Reason} ->
            {reply, {?false, Reason}};
        ok ->
            ok 
    end;

%% %% 请求战斗信息
%% handle(21425, {}, #role{id = RoleId, pid = RolePid}) ->
%%     zs_war_zone:info(RoleId, {push_combat_info, RoleId, RolePid}),
%%     ok;
%% 
%% %% 战斗次数奖励领取
%% handle(21427, {Type, Num}, Role) ->
%%     case zs_war:reward(Role, Type, Num) of 
%%         {false, Reason} ->
%%             {reply, {?false, Reason, Type, Num}};
%%         ok ->
%%             ok 
%%     end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
