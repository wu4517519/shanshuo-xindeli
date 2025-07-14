%%----------------------------------------------------
%%  跨服冠军赛rpc处理
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_cluster_champion_rpc).
-export([handle/3]).
-export([apply_do_calc_rank/6]).

-include("common.hrl").
-include("role.hrl").
-include("cluster_dynamic_group.hrl").
-include("var.hrl").
-include("arena_champion.hrl").
-include("trigger.hrl").

%% 获取冠军赛状态信息
handle(26200, {}, _Role) ->
    Sid = sys_env:get(arena_cluster_champion_srv_id, cluster_dynamic_group:group_main_srvid(?cluster_group_type_normal)),
    case Sid of
        undefined ->
            {reply, {0, 0, 0, 0, 0, 0, 0, 0, 0, <<>>, 1}};
        _ ->
            cluster_lib:cast(Sid, arena_cluster_champion_mgr, info, [{push_state, get('@conn_pid')}]),
            ok
    end;

%% 获取角色基本信息
handle(26201, {}, Role) ->
    arena_cluster_champion:push_base(Role),
    ok;

%% @doc 我的比赛信息
handle(26202, {}, #role{id = RoleId}) ->
    arena_cluster_champion_mgr:apply({arena_cluster_champion, push_role_pk, [{RoleId, get('@conn_pid')}]}),
    ok;

%% @doc 竞猜信息
handle(26203, {}, #role{id = RoleId}) ->
    arena_cluster_champion_mgr:apply({arena_cluster_champion, push_guess, [{RoleId, get('@conn_pid')}]}),
    ok;

%% 竞猜押注
handle(26204, {Type, Val}, Role = #role{pid = RolePid, id = RoleId}) when Val >= 10 ->
    case sky_ladder_mgr:check_open(Role) of
        true ->
            arena_cluster_champion_mgr:apply({arena_cluster_champion, guess_bet, [{RoleId, RolePid, get('@conn_pid'), Type, Val}]});
        _ -> skip
    end,
    ok;
handle(26204, _, _Role) ->
    ok;

%% 我的竞猜信息
handle(26205, {}, #role{id = RoleId}) ->
    arena_cluster_champion_mgr:apply({arena_cluster_champion, push_role_guess, [{RoleId, get('@conn_pid')}]}),
    ok;

%% 上期冠军赛成绩
handle(26206, {}, #role{id = RoleId}) ->
    arena_cluster_champion_mgr:apply({arena_cluster_champion, push_role_result, [{RoleId, get('@conn_pid')}]}),
    ok;

%% 获取PK信息
handle(26208, {}, #role{id = RoleId}) ->
    arena_cluster_champion_mgr:apply({arena_cluster_champion, push_role_pk_log, [{RoleId, get('@conn_pid')}]}),
    ok;

%% 获取32强信息
handle(26209, {}, _Role) ->
    arena_cluster_champion_mgr:apply({arena_cluster_champion, push_role_champion, [{champion_64, get('@conn_pid')}]}),
    ok;

%% 获取8强信息
handle(26210, {}, _Role) ->
    arena_cluster_champion_mgr:apply({arena_cluster_champion, push_role_champion, [{champion_8, get('@conn_pid')}]}),
    ok;

%% @doc 获取当前32/4强竞猜位置信息
handle(26211, {}, _Role) ->
    arena_cluster_champion_mgr:apply({arena_cluster_champion, push_guess_pos, [get('@conn_pid')]}),
    ok;

%% @doc 获取当前32/4强位置对战信息
handle(26212, {Group, Pos}, _Role) ->
    arena_cluster_champion_mgr:apply({arena_cluster_champion, push_pos_pk, [{get('@conn_pid'), Group, Pos}]}),
    ok;

%% 获取前三名玩家信息
handle(26213, {}, Role) ->
    L = arena_cluster_champion_lib:get_ext(rank_top, []),
    CliL = [{R, get_worship(TarRoleId), role_misc:worship_status(Role, TarRoleId, ?role_worship_type_cluster_champion)} || R = #arena_champion_role{id = TarRoleId} <- L],
    {reply, {CliL}};

%% 获取排行榜信息
handle(26214, {}, Role = #role{id = RoleId, pid = RolePid, max_power = MaxPower2}) ->
    erlang:spawn(fun() -> do_calc_rank(RoleId, RolePid, MaxPower2) end),
%%    {MyRank, MyPower, Score} = case arena_cluster_champion_lib:get_role(RoleId) of
%%                            {ok, #arena_champion_role{rank = Rank1, max_power = MaxPower1, score = Score1}} -> {Rank1, MaxPower1, Score1};
%%                            _ -> {0, MaxPower2, 0}
%%                        end,
%%    Worship = var:get_role_var(RoleId, other, ?var_role_var_cluster_champion_worship, 0),
%%    %% L = arena_cluster_champion_lib:get_ext(rank_list, []),
%%    L = arena_cluster_champion_lib:list_rank(100),
%%    CliL = [{R, get_worship(TarRoleId), role_misc:worship_status(Role, TarRoleId, ?role_worship_type_cluster_champion)} || R = #arena_champion_role{id = TarRoleId} <- L],
%%    {reply, {MyRank, Worship, MyPower, CliL, Score}};
    ok;

%% @doc 参与了冠军赛（用于成就触发）
handle(26216, {}, Role) ->
    NRole2 = role_trigger:fire(#evt_cluster_champion_join{}, Role),
    {ok, NRole2};


%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.

do_calc_rank(RoleId, RolePid, MaxPower2) ->
    {MyRank, MyPower, Score} = case arena_cluster_champion_lib:get_role(RoleId) of
                                   {ok, #arena_champion_role{rank = Rank1, max_power = MaxPower1, score = Score1}} -> {Rank1, MaxPower1, Score1};
                                   _ -> {0, MaxPower2, 0}
                               end,
    Worship = var:get_role_var(RoleId, other, ?var_role_var_cluster_champion_worship, 0),
    L = arena_cluster_champion_lib:list_rank(100),
    CliL = [{R, get_worship(TarRoleId)} || R = #arena_champion_role{id = TarRoleId} <- L],
    role_lib:cast(by_pid, RolePid, {?MODULE, apply_do_calc_rank, [MyRank, Worship, MyPower, CliL, Score]}),
    ok.
apply_do_calc_rank(Role, MyRank, Worship, MyPower, RankL, Score) ->
    CliL = [{R, WorshipNum, role_misc:worship_status(Role, TarRoleId, ?role_worship_type_cluster_champion)} || {R = #arena_champion_role{id = TarRoleId}, WorshipNum} <- RankL],
    sys_conn:pack_send(26214, {MyRank, Worship, MyPower, CliL, Score}),
    ok.

%% @doc 获取点赞数
get_worship({Id, <<>>}) -> 11 + Id rem 50;
get_worship(RoleId = {Id, Sid}) ->
    case catch cluster_lib:call(Sid, var, get_role_var, [RoleId, other, ?var_role_var_cluster_champion_worship, 0]) of
        Count when is_integer(Count) -> Count;
        _ -> 11 + Id rem 50
    end.
