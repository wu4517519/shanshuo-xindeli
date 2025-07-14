%%----------------------------------------------------
%%  跨服竞技场协议
%%
%% @author 
%%----------------------------------------------------
-module(arena_cluster_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("arena_cluster.hrl").
-include("var.hrl").

%% 个人信息
handle(25600, {}, Role) ->
    arena_cluster:push(Role),
    ok;

%% 队伍信息
handle(25601, {}, Role) ->
    NRole = arena_cluster:init_refresh_list(Role),
    arena_cluster:push_list(NRole, 0),
    {ok, NRole};

%% @doc 获取挑战玩家信息
handle(25602, {Rid, SrvId}, Role) ->
    case arena_cluster:get_target_info(Role, {Rid, SrvId}) of
        {ok, Data} ->
            {reply, Data};
        _Err ->
            ?DEBUG("====~w ~w", [{Rid,SrvId}, _Err]),
            ok
    end;

%% @doc 布阵
handle(25604, {Type, Formations}, Role) ->
    case arena_cluster:set_formation_sys(Role, Type, Formations) of
        {ok, NRole} ->
            MsgT = util:if_true(Type == ?arena_cluster_formation_type_def, ?T("防守阵容保存成功"), <<>>),
            {reply, {?true, MsgT}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 请求布阵
handle(25605, {Type}, Role) ->
    case arena_cluster:get_formation_sys(Role, Type) of
        {ok, NRole, L} ->
            {reply, {Type, L}, NRole};
        _ ->
            {reply, {Type, []}}
    end;

%% 挑战指定玩家
handle(25606, {Rid, SrvId, IsAuto}, Role) ->
    case role_misc:check_cd(rpc_25606, 2000) of
        true ->
            role:send_buff_begin(),
            case arena_cluster:combat(Role, {Rid, SrvId}, IsAuto) of
                ok ->
                    role:send_buff_flush(),
                    {reply, {?true, <<>>}};
                {ok, NRole} ->
                    role:send_buff_flush(),
                    {reply, {?true, <<>>}, NRole};
                {false, Reason} ->
                    role:send_buff_clean(),
                    {reply, {?false, Reason}}
            end;
        _ ->
            {reply, {?false, ?T("操作过于频繁，请稍等几秒钟")}}
    end;

%% 获取今天已领取挑战奖励信息
handle(25607, {}, Role) ->
    arena_cluster:push_day_reward(Role),
    ok;

%% 领取每日挑战奖励
handle(25608, {Num}, Role) ->
    case arena_cluster:get_day_reward(Role, Num) of
        {ok, NRole} ->
            {reply, {?true, ?T("领取成功")}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 刷新玩家列表
handle(25609, {}, Role) ->
    case arena_cluster:refresh_list(Role) of
        {ok, NRole, NewRefTime} ->
            {reply, {?true, ?T("刷新成功"), NewRefTime}, NRole};
        {false, Reason, RefTime} ->
            {reply, {?false, Reason, RefTime}}
    end;

%% 判断活动是否开启
handle(25610, {}, Role) ->
    arena_cluster:push_open(Role),
    ok;

%% 请求翻牌数据
handle(25612, {}, Role) ->
    arena_cluster:push_turn_card(Role),
    ok;

%% 请求翻牌
handle(25613, {Pos}, Role) ->
    case arena_cluster:turn_card(Role, Pos) of
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 获取前三名玩家信息
handle(25614, {}, Role) ->
    L = arena_cluster_lib:cluster_hero_hall(),
    CliL = [{R, var:get_role_var_cluster(TarRoleId, other, ?var_role_var_worship_arena_cluster, 0), role_misc:worship_status(Role, TarRoleId, ?role_worship_type_arena_cluster)} || R = #arena_cluster_role{id = TarRoleId = {_, SrvId}} <- L, SrvId =/= <<"">>],
    {reply, {CliL}};

%% 获取排行榜信息
handle(25615, {}, #role{id = RoleId, m_arena_cluster = #m_arena_cluster{best_rank = BestRank}}) ->
    L = arena_cluster_lib:cluster_list_rank(100),
    CliL = arena_cluster_lib:rank_role_to_cli(L),
    MyRank = arena_cluster_lib:cluster_role_rank(RoleId),
    {reply, {MyRank, BestRank, CliL}};

%% 请求日志
handle(25616, {Type}, Role = #role{id = RoleId}) ->
    arena_cluster_lib:push_log(Role, Type),
    var:update_role_var_list(RoleId, other, [{del, ?var_role_var_arena_cluster_def_lose}]),
    arena_cluster:push_red_point(Role),
    ok;

%% 请求日志详细
handle(25617, {Type, LogId}, Role) ->
    arena_cluster_lib:push_log_info(Role, Type, LogId),
    ok;

%% 请求日志详细
handle(25618, {}, Role) ->
    arena_cluster:push_red_point(Role),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
