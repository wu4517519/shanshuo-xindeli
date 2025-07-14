%%%-------------------------------------------------------------------
%%% 阵法
%%% @author liufenglin 24003941@qq.com
%%%-------------------------------------------------------------------
-module(formation_rpc).

%% API
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("formation.hrl").
-include("combat.hrl").
%%%% 请求自身阵法
%%handle(11200, {}, Role) ->
%%    NewRole = formation_lib:get_info(Role),
%%    {ok, NewRole};

%% 获取功能阵法信息
handle(11211, {SysType}, Role) ->
    case formation:push_sys_formation(Role, SysType) of
        {ok, NRole} ->
            {ok, NRole};
        _ ->
            ok
    end;

%% 更换自身阵法
handle(11212, {0, FormationType, PosInfo, HallowsId}, Role) ->
    case formation_lib:set_formation(Role, FormationType, PosInfo, HallowsId) of
        {ok, Role1} ->
            {ok, NRole} = role_misc:calc_power(Role1),
            NRole2 = partner_lib:ref_formation_attr(NRole, 0),
            {reply, {?true, ?T("阵法设置成功"), 0}, NRole2};
        {false, Reason} ->
            {reply, {?false, Reason, 0}}
    end;

%% 设置功能阵法
handle(11212, {SysType, FormationType, PosInfo, HallowsId}, Role) ->
    case formation:set_sys_formation(Role, SysType, FormationType, PosInfo, HallowsId) of
        {ok, NRole} ->
            role_robot:sync_role(NRole),
            {reply, {?true, ?T("阵法设置成功"), SysType}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason, SysType}}
    end;

%% 请求功能阵法上阵伙伴ID
handle(11213, {FormationTypes}, Role) ->
    formation_lib:push_formation_list(Role, FormationTypes, []),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role = #role{s_event = _SEvent}) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w ~w", [?MODULE, _Cmd, _Data, _SEvent]),
    {error, unknow_command}.
