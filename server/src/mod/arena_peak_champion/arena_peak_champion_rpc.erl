%%----------------------------------------------------
%%  巅峰冠军赛
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_peak_champion_rpc).
-export([handle/3]).
-export([apply_do_calc_rank/8]).

-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("arena_peak_champion.hrl").

%% 赛程整体实时状态信息
handle(27700, {}, Role) ->
    case arena_peak_champion:check_open(Role) of
        false ->
            {reply, {0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 1}};
        _ ->
            case arena_peak_champion:get_main_id(Role) of
                undefined ->
                    {reply, {0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 1}};
                Sid ->
                    case cluster_lib:cast(Sid, arena_peak_champion_mgr, info, [{push_state, get('@conn_pid')}]) of
                        {error, _} -> {reply, {0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 1}};
                        _ -> ok
                    end
            end
    end;

%% 获取角色基本信息
handle(27701, {}, Role) ->
    arena_peak_champion:push_base(Role),
    ok;

%% @doc 我的比赛信息
handle(27702, {}, Role = #role{id = RoleId}) ->
    case arena_peak_champion:check_open(Role) of
        false -> ok;
        _ ->
            case arena_peak_champion:get_main_id(Role) of
                undefined -> ok;
                Sid ->
                    cluster_lib:cast(Sid, arena_peak_champion_mgr, apply, [{arena_peak_champion, push_role_pk, [{RoleId, get('@conn_pid')}]}]),
                    ok
            end
    end;

%% @doc 竞猜信息
handle(27703, {}, Role = #role{id = RoleId}) ->
    case arena_peak_champion:check_open(Role) of
        false -> ok;
        _ ->
            case arena_peak_champion:get_main_id(Role) of
                undefined -> ok;
                Sid ->
                    cluster_lib:cast(Sid, arena_peak_champion_mgr, apply, [{arena_peak_champion, push_guess, [{RoleId, get('@conn_pid')}]}]),
                    ok
            end
    end;

%% 竞猜押注 %% todo
handle(27704, {Type, Val}, Role = #role{pid = RolePid, id = RoleId}) when Val >= 1 ->
%%handle(27704, {Type, Val}, Role = #role{pid = RolePid, id = RoleId}) ->
    case arena_peak_champion:check_open(Role) of
        false -> ok;
        _ ->
            case arena_peak_champion:get_main_id(Role) of
                undefined -> ok;
                Sid ->
                    cluster_lib:cast(Sid, arena_peak_champion_mgr, apply, [{arena_peak_champion, guess_bet, [{RoleId, RolePid, get('@conn_pid'), Type, Val}]}]),
                    ok
            end
    end;

%% 我的竞猜信息
handle(27705, {}, Role = #role{id = RoleId}) ->
    case arena_peak_champion:check_open(Role) of
        false -> ok;
        _ ->
            case arena_peak_champion:get_main_id(Role) of
                undefined -> ok;
                Sid ->
                    cluster_lib:cast(Sid, arena_peak_champion_mgr, apply, [{arena_peak_champion, push_role_guess, [{RoleId, get('@conn_pid')}]}]),
                    ok
            end
    end;

%% 上期冠军赛成绩 %% todo
handle(27706, {}, Role = #role{id = RoleId}) ->
    case arena_peak_champion:check_open(Role) of
        false -> ok;
        _ ->
            case arena_peak_champion:get_main_id(Role) of
                undefined -> ok;
                Sid ->
                    cluster_lib:cast(Sid, arena_peak_champion_mgr, apply, [{arena_peak_champion, push_role_result, [{RoleId, get('@conn_pid')}]}]),
                    ok
            end
    end;

%% 获取PK信息
handle(27707, {}, Role = #role{id = RoleId}) ->
    case arena_peak_champion:check_open(Role) of
        false -> ok;
        _ ->
            case arena_peak_champion:get_main_id(Role) of
                undefined -> ok;
                Sid ->
                    cluster_lib:cast(Sid, arena_peak_champion_mgr, apply, [{arena_peak_champion, push_guess_update, [{RoleId, get('@conn_pid')}]}]),
                    ok
            end
    end;

%% 获取PK信息
handle(27708, {}, Role = #role{id = RoleId}) ->
    case arena_peak_champion:check_open(Role) of
        false -> ok;
        _ ->
            case arena_peak_champion:get_main_id(Role) of
                undefined -> ok;
                Sid ->
                    cluster_lib:cast(Sid, arena_peak_champion_mgr, apply, [{arena_peak_champion, push_role_pk_log, [{RoleId, get('@conn_pid')}]}]),
                    ok
            end
    end;

%% 获取晋级赛信息
handle(27709, {ZoneId, 1}, Role) ->
    case arena_peak_champion:check_open(Role) of
        false -> ok;
        _ ->
            case arena_peak_champion:get_main_id(ZoneId) of
                undefined -> ok;
                Sid ->
                    cluster_lib:cast(Sid, arena_peak_champion_mgr, apply, [{arena_peak_champion, push_role_champion, [{champion_256, ZoneId, get('@conn_pid')}]}]),
                    ok
            end
    end;

%% 获取64强信息
handle(27709, {ZoneId, _}, Role) ->
    case arena_peak_champion:check_open(Role) of
        false -> ok;
        _ ->
            case arena_peak_champion:get_main_id(ZoneId) of
                undefined -> ok;
                Sid ->
                    cluster_lib:cast(Sid, arena_peak_champion_mgr, apply, [{arena_peak_champion, push_role_champion, [{champion_64, ZoneId, get('@conn_pid')}]}]),
                    ok
            end
    end;

%% 获取8强信息
handle(27710, {ZoneId}, Role) ->
    case arena_peak_champion:check_open(Role) of
        false -> ok;
        _ ->
            case arena_peak_champion:get_main_id(ZoneId) of
                undefined -> ok;
                Sid ->
                    cluster_lib:cast(Sid, arena_peak_champion_mgr, apply, [{arena_peak_champion, push_role_champion, [{champion_4, ZoneId, get('@conn_pid')}]}]),
                    ok
            end
    end;

%% @doc 获取当前32/4强竞猜位置信息
handle(27711, {}, Role) ->
    case arena_peak_champion:check_open(Role) of
        false -> ok;
        _ ->
            case arena_peak_champion:get_main_id(Role) of
                undefined -> ok;
                Sid ->
                    cluster_lib:cast(Sid, arena_peak_champion_mgr, apply, [{arena_peak_champion, push_guess_pos, [get('@conn_pid')]}]),
                    ok
            end
    end;

%% @doc 获取当前32/4强位置对战信息
handle(27712, {ZoneId, Type, Group, Pos}, Role) ->
    case arena_peak_champion:check_open(Role) of
        false -> ok;
        _ ->
            case arena_peak_champion:get_main_id(ZoneId) of
                undefined -> ok;
                Sid ->
                    cluster_lib:cast(Sid, arena_peak_champion_mgr, apply, [{arena_peak_champion, push_pos_pk, [{ZoneId, Type, Group, Pos, get('@conn_pid')}]}]),
%%                    arena_cluster_champion_mgr:apply({arena_cluster_champion, push_pos_pk, [{get('@conn_pid'), Group, Pos}]}),
                    ok
            end
    end;

%% @doc 旧赛季排行榜信息(只有前8名数据)
handle(27713, {0, Period}, Role) ->
    case arena_peak_champion:check_open(Role) of
        false -> ok;
        _ ->
            case arena_peak_champion:get_main_id(Role) of
                undefined -> ok;
                Sid ->
                    RankL = arena_peak_champion_db:cluster_list_rank(Sid, 8),
                    {reply, {0, Period, RankL}}
            end
    end;
handle(27713, {ZoneId, Period}, Role) ->
    case arena_peak_champion:check_open(Role) of
        false -> ok;
        _ ->
            case arena_peak_champion:get_main_id(Role) of
                undefined -> ok;
                Sid ->
                    RankL = arena_peak_champion_db:cluster_list_rank(Sid, 8),
                    {reply, {ZoneId, Period, RankL}}
            end
    end;

%% @doc 本赛季排行榜信息
handle(27714, {0, Start, End}, Role = #role{id = RoleId, pid = RolePid}) ->
    case arena_peak_champion:check_open(Role) of
        false -> {reply, {0, 0, 0, 0, [], 0, Start, End, 0}};
        _ ->
            Sid = arena_peak_champion:get_main_id(Role),
            erlang:spawn(fun() -> do_calc_rank(RoleId, RolePid, Sid, 0, Sid, Start, End) end),
%%            Worship = var:get_role_var(RoleId, other, ?var_role_var_peak_champion_worship, 0),
%%            {NowRank, Score, Power, _Group256, _Group64} = arena_peak_champion_db:cluster_role_rank_info(Sid, RoleId),
%%            RankL = arena_peak_champion_db:cluster_list_rank(Sid, Start, End),
%%            CliL = [{R, get_worship(TarRoleId), role_misc:worship_status(Role, TarRoleId, ?role_worship_type_peak_champion)} || R = #arena_peak_rank{id = TarRoleId} <- RankL],
%%            {Num, _} = var:get_var(Role, five, ?var_day_five_worship_peak_champion, {0, []}),
%%            {reply, {NowRank, Worship, Power, Score, CliL, 0, Start, End, Num}}
            ok
    end;
handle(27714, {ZoneId, Start, End}, Role = #role{id = RoleId, pid = RolePid}) ->
    case arena_peak_champion:check_open(Role) of
        false -> {reply, {0, 0, 0, 0, [], ZoneId, Start, End, 0}};
        _ ->
            Sid = arena_peak_champion:get_main_id(Role),
            MainId = arena_peak_champion:get_main_id(ZoneId),
%%            Worship = var:get_role_var(RoleId, other, ?var_role_var_peak_champion_worship, 0),
            erlang:spawn(fun() -> do_calc_rank(RoleId, RolePid, Sid, ZoneId, MainId, Start, End) end),


%%            {NowRank, Score, Power, _Group256, _Group64} = arena_peak_champion_db:cluster_role_rank_info(Sid, RoleId),
%%            RankL = arena_peak_champion_db:cluster_list_rank(MainId, Start, End),
%%            CliL = [{R, get_worship(TarRoleId), role_misc:worship_status(Role, TarRoleId, ?role_worship_type_peak_champion)} || R = #arena_peak_rank{id = TarRoleId} <- RankL],
%%            {Num, _} = var:get_var(Role, five, ?var_day_five_worship_peak_champion, {0, []}),
%%            {reply, {NowRank, Worship, Power, Score, CliL, ZoneId, Start, End, Num}}
            ok
    end;

%% 设置阵法
handle(27725, {Formations}, Role) ->
    case arena_peak_champion:set_formation_sys(Role, Formations) of
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 请求布阵
handle(27726, {}, Role) ->
    case arena_peak_champion:get_formation_sys(Role) of
        {ok, NRole, L} ->
            {reply, {L}, NRole};
        _ ->
            {reply, {[]}}
    end;

%% 请求红点
handle(27730, {}, Role) ->
    arena_peak_champion:get_point_info(Role),
    ok;

%% 请求红点
handle(27731, {Type}, Role) ->
    {ok, NRole} = arena_peak_champion:do_point(Role, Type),
    {ok, NRole};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.

do_calc_rank(RoleId, RolePid, Sid, ZoneId, MainId, Start, End) ->
    {NowRank, Score, Power, _Group256, _Group64} = arena_peak_champion_db:cluster_role_rank_info(Sid, RoleId),
    RankL = arena_peak_champion_db:cluster_list_rank(MainId, Start, End),
    CliL = [{R, get_worship(TarRoleId)} || R = #arena_peak_rank{id = TarRoleId} <- RankL],
    role_lib:cast(by_pid, RolePid, {?MODULE, apply_do_calc_rank, [NowRank, Power, Score, CliL, ZoneId, Start, End]}),
    ok.
apply_do_calc_rank(Role = #role{id = RoleId}, NowRank, Power, Score, RankL, ZoneId, Start, End) ->
    {Num, _} = var:get_var(Role, five, ?var_day_five_worship_peak_champion, {0, []}),
    Worship = var:get_role_var(RoleId, other, ?var_role_var_peak_champion_worship, 0),
    CliL = [{R, WorshipNum, role_misc:worship_status(Role, TarRoleId, ?role_worship_type_peak_champion)} || {R = #arena_peak_rank{id = TarRoleId}, WorshipNum} <- RankL],
    sys_conn:pack_send(27714, {NowRank, Worship, Power, Score, CliL, ZoneId, Start, End, Num}),
    ok.

%% @doc 获取点赞数
get_worship({Id, <<>>}) -> 11 + Id rem 50;
get_worship(RoleId = {Id, Sid}) ->
    case catch cluster_lib:call(Sid, var, get_role_var, [RoleId, other, ?var_role_var_peak_champion_worship, 0]) of
        Count when is_integer(Count) -> Count;
        _ -> 11 + Id rem 50
    end.