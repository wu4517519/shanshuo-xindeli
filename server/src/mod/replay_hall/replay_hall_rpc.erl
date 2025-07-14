%%----------------------------------------------------
%%  录像大厅
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(replay_hall_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("replay_hall.hrl").
-include("link.hrl").

%% 获取个人录像信息
handle(19901, {Type}, Role) ->
    {reply, {Type, replay_hall:list_role(Role, Type)}};

%% 查看公共录像信息
handle(19902, {Type, CondType, Start, Num}, Role) ->
    {reply, replay_hall:list(Role, Type, CondType, Start, Num)};

%% 点赞录像
handle(19903, {Id, SrvId, CombatType}, Role) ->
    case replay_hall:like(Role, Id, SrvId, CombatType) of
        {false, Reason} ->
            {reply, {?false, Reason, Id}};
        {ok, NRole} ->
            {reply, {?true, <<>>, Id}, NRole}
    end;

%% 收集
handle(19904, {Id, Type, SrvId, CombatType}, Role) ->
    case replay_hall:collect(Role, Id, Type, SrvId, CombatType) of
        {false, Reason} ->
            {reply, {?false, Reason, Id, Type}};
        {ok, NRole} ->
            Msg = util:if_true(Type =:= 0, ?T("取消成功"), ?T("收藏成功")),
            {reply, {?true, Msg, Id, Type}, NRole}
    end;

%% 分享
handle(19905, {Id, Channel, SrvId, CombatType}, Role) ->
    case role_misc:check_cd(replay_hall_share, ?sec_ms(10)) of
        false ->
            {reply, {?false, ?T("分享频率太快，请稍后再试")}};
        _ ->
            case replay_hall:share(Role, Id, Channel, SrvId, CombatType) of
                {false, Reason} ->
                    {reply, {?false, Reason}};
                {ok, NRole} ->
                    {reply, {?true, <<>>}, NRole}
            end
    end;

%% 获取角色基本信息
handle(19906, {}, Role) ->
    replay_hall:push_base(Role),
    ok;

%% 获取录像伙伴信息
handle(19907, {Id, PartnerId, Type, SrvId, CombatType}, _Role) ->
    case cluster_lib:call(SrvId, replay_hall, get_partner, [Id, PartnerId, Type, SrvId, CombatType]) of
        {ok, P} ->
            {reply, {Id, PartnerId, Type, P}};
        _ ->
            ok
    end;

%% 点击查看聊天录像信息
handle(19908, {HallSrvId, Id, SrvId, CombatType, Channel}, Role = #role{link = #link{conn_pid = ConnPid}, id = RoleId}) ->
    LikeL = var:get_var(Role, day, ?var_day_replay_like, []),
    #replay_role{list = Collects} = replay_hall_lib:get_role_replay({RoleId, ?replay_type_role_collect}),
    cluster_lib:cast(HallSrvId, replay_hall, push_say_replay, [ConnPid, LikeL, Collects, Id, SrvId, CombatType, Channel]),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
