%%----------------------------------------------------
%%  天梯协议
%%
%% @author 
%%----------------------------------------------------
-module(sky_ladder_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("sky_ladder.hrl").
-include("var.hrl").
-include("trigger.hrl").

%% 个人信息
handle(24300, {}, Role) ->
    sky_ladder:push(Role),
    ok;

%% 挑战列表
handle(24301, {}, Role) ->
    ?DEBUG("角色[~ts]请求挑战列表信息", [Role#role.name]),
    NRole = sky_ladder:init_refresh_list(Role),
    sky_ladder:push_list(NRole, 0),
    {ok, NRole};

%% @doc 获取挑战玩家信息
handle(24302, {Rid, SrvId}, Role) ->
    case sky_ladder:get_target_info(Role, {Rid, SrvId}) of
        {ok, Data} -> {reply, Data};
        _Err ->
            ?DEBUG("====~w ~w", [{Rid,SrvId}, _Err]),
            ok
    end;

%% 挑战指定玩家
handle(24303, {Rid, SrvId}, Role) ->
    case sky_ladder:combat(Role, {Rid, SrvId}) of
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}};
        {false, Reason, NewRole} ->
            {reply, {?false, Reason}, NewRole}
    end;

%% 刷新列表
handle(24304, {}, Role) ->
    case sky_ladder:refresh_list(Role) of
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 购买挑战次数
handle(24305, {}, Role) ->
    case sky_ladder:buy_combat_num(Role) of
        {ok, NRole} ->
            {reply, {?true, ?T("购买成功")}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 一键挑战
handle(24306, {}, Role) ->
    case sky_ladder:auto_combat(Role) of
        {ok, NRole} ->
            {reply, {?true, ?T("挑战成功")}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 获取前三名玩家信息
handle(24308, {}, Role) ->
    L = sky_ladder:hero_hall(),
    CliL = [{R, var:get_role_var_cluster(TarRoleId, other, ?var_role_var_worship_sky_ladder, 0), role_misc:worship_status(Role, TarRoleId, ?role_worship_type_sky_ladder)} || R = #sky_ladder_role{id = TarRoleId = {_, SrvId}} <- L, SrvId =/= <<"robot">>],
    {reply, {CliL}};

%% 获取排行榜信息
handle(24309, {}, #role{id = RoleId, m_sky_ladder = #m_sky_ladder{best_rank = BestRank}}) ->
    L = sky_ladder:list_rank(256),
    MyRank = sky_ladder:role_rank(RoleId),
    {reply, {MyRank, BestRank, L}};

%% 竞技日志
handle(24310, {}, #role{id = RoleId = {_, SrvId}}) ->
    #sky_ladder_role_log{logs = Logs} = sky_ladder:get_log(RoleId),
    var:update_role_var_list(RoleId, other, [{del, ?var_role_var_sky_ladder_def_lose}]),
    {reply, {SrvId, Logs}};

%% 大神风采
handle(24311, {}, _Role) ->
    #sky_ladder_role_log{logs = Logs} = sky_ladder:get_log(0),
    SrvId = sky_ladder_mgr:srv_id(),
    NewSrvId = util:if_true(SrvId =:= undefined, sys_env:get(server_id), SrvId),
    {reply, {NewSrvId, Logs}};

%% 活动是否开启
handle(24312, {}, Role) ->
    sky_ladder:push_open(Role),
    ok;

%% 活动是否开启
handle(24313, {}, Role) ->
    sky_ladder:push_can_worship(Role),
    ok;

%% 活动是否开启
handle(24314, {}, Role) ->
    sky_ladder:push_def_lose(Role),
    ok;

%% 购买挑战次数
handle(24315, {}, Role) ->
    case sky_ladder:buy_combat_time(Role) of
        {ok, NRole} ->
            {reply, {?true, ?T("购买成功")}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% @doc 获取挑战玩家信息
handle(24316, {Rid, SrvId, Pos}, Role) ->
    case sky_ladder:find_partner(Role, {Rid, SrvId}, Pos) of
        ok ->
            {reply, {?true, <<>>}};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 天梯录像分享
handle(24318, {ReplayId, SrvId, ChannelId, TargetName}, Role = #role{name = Name}) ->
    case role_misc:check_cd(rpc_24318, 10000) of
        true ->
            Msg = util:format_ex(?T("我在天梯进行了一场战斗，点击观看英勇战况~s"), [color:format({combat_replay, {SrvId, Name, TargetName, ReplayId}})]),
            say:speak(Role, #{from => sys, channel => ChannelId, check => <<Name/binary, TargetName/binary>>, len => 0, msg => Msg}),
            NRole = role_trigger:fire(#evt_replay_share{}, Role),
            {reply, {?true, ?T("")}, NRole};
        _ ->
            {reply, {?false, ?T("分享过于频繁...")}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.