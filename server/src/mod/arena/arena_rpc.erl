%%----------------------------------------------------
%%  竞技RPC
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(arena_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("arena.hrl").
-include("arena_champion.hrl").
-include("var.hrl").
-include("formation.hrl").

%% 个人信息
handle(20200, {}, Role) ->
    arena:push(Role),
    ok;

%% 挑战列表
handle(20201, {}, Role) ->
    ?DEBUG("角色[~ts]请求挑战列表信息", [Role#role.name]),
    NRole = arena:init_refresh_list(Role),
    arena:push_list(NRole, 0),
    {ok, NRole};

%% @doc 获取挑战玩家信息
handle(20202, {Rid, SrvId}, Role) ->
    case arena:get_target_info(Role, {Rid, SrvId}) of
        {ok, Data} ->
            {reply, Data};
        _Err -> 
            ?DEBUG("====~w ~w", [{Rid,SrvId}, _Err]),
            ok
    end;

%% 挑战指定玩家
handle(20203, {Rid, SrvId, IsAuto}, Role) ->
    case role_misc:check_cd(rpc_20203, 1000) of
        true ->
            role:send_buff_begin(),
            case arena:combat(Role, {Rid, SrvId}, IsAuto) of
                {ok, NRole} ->
                    role:send_buff_flush(),
                    {reply, {?true, <<>>}, NRole};
                {false, Reason} ->
                    role:send_buff_clean(),
                    {reply, {?false, Reason}};
                {false, Reason, NRole} ->
                    role:send_buff_flush(),
                    {reply, {?false, Reason}, NRole}
            end;
        _ ->
            {reply, {?false, ?T("操作过于频繁，请稍等几秒钟")}}
    end;

%% @doc 获取挑战玩家信息
handle(20204, {Rid, SrvId, Pos}, Role) ->
    case arena:find_partner(Role, {Rid, SrvId}, Pos) of
        ok ->
            {reply, {?true, <<>>}};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 刷新玩家列表
handle(20206, {}, Role) ->
    case arena:refresh_list(Role) of 
        {ok, NRole} ->
            {reply, {?true, ?T("刷新成功")}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 购买挑战次数
handle(20207, {BuyNum}, Role) ->
    case arena:buy_combat_num(Role, BuyNum) of
        {ok, NRole} ->
            {reply, {?true, ?T("购买成功")}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 获取今天已领取挑战奖励信息 
handle(20208, {}, Role) ->
    arena:push_season_reward(Role),
    ok;

%% 领取赛季挑战奖励
handle(20209, {Num}, Role) ->
    case arena:season_reward(Role, Num) of
        {ok, NRole} ->
            {reply, {?true, ?T("领取成功")}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 获取前三名玩家信息
handle(20220, {}, Role) ->
    L = arena_lib:list_rank(3),
    CliL = [{R, var:get_role_var(TarRoleId, other, ?var_role_var_worship, 0), role_misc:worship_status(Role, TarRoleId)} || R = #arena_role{id = TarRoleId} <- L],
    {reply, {CliL}};

%% 获取排行榜信息
handle(20221, {}, Role = #role{id = RoleId}) ->
    case rank:check_rank_cond(Role) of
        ok ->
            Worship = var:get_role_var(RoleId, other, ?var_role_var_worship, 0),
            L = arena_lib:list_rank(100),
            CliL = [{R, var:get_role_var(TarRoleId, other, ?var_role_var_worship, 0), role_misc:worship_status(Role, TarRoleId)} || R = #arena_role{id = TarRoleId} <- L],
            case arena_lib:get_role(RoleId) of
                {ok, #arena_role{rank = MyRank, score = MyScore}} ->
                    {reply, {MyRank, MyScore, Worship, CliL}};
                _ ->
                    {reply, {0, arena_data:get_const(init_score), Worship, CliL}}
            end;
        _ ->
            ok
    end;

%% 竞技日志
handle(20222, {}, #role{id = RoleId}) ->
    #arena_role_log{logs = Logs} = arena_lib:get_log(RoleId),
    var:update_role_var_list(RoleId, other, [{del, ?var_role_var_arena_def_lose}]),
    {reply, {Logs}};

%% 防守失败标识
handle(20223, {}, Role) ->
    arena:push_def_lose(Role),
    ok;

%%--------------- 冠军赛--------------------

%% 获取冠军赛状态信息
handle(20250, {}, _Role) ->
    arena_champion_mgr:info({push_state, get('@conn_pid')}),
    ok;

%% 获取角色基本信息
handle(20251, {}, Role) ->
    arena_champion:push_base(Role),
    ok;

%% @doc 我的比赛信息
handle(20252, {}, #role{id = RoleId}) ->
    arena_champion_mgr:apply({arena_champion, push_role_pk, [{RoleId, get('@conn_pid')}]}),
    ok;

%% @doc 竞猜信息
handle(20253, {}, #role{id = RoleId}) ->
    arena_champion_mgr:apply({arena_champion, push_guess, [{RoleId, get('@conn_pid')}]}),
    ok;

%% 竞猜押注
handle(20254, {Type, Val}, Role = #role{pid = RolePid, id = RoleId}) when Val >= 10 ->
    case arena:check_open(Role) of 
        true ->
            arena_champion_mgr:apply({arena_champion, guess_bet, [{RoleId, RolePid, get('@conn_pid'), Type, Val}]});
        _ -> skip 
    end,
    ok;
handle(20254, _, _Role) ->
    ok;

%% 我的竞猜信息
handle(20255, {}, #role{id = RoleId}) ->
    arena_champion_mgr:apply({arena_champion, push_role_guess, [{RoleId, get('@conn_pid')}]}),
    ok;

%% 上期冠军赛成绩
handle(20256, {}, Role) ->
    arena_champion:push_role_result(Role),
    ok;

%% 获取PK信息
handle(20258, {}, #role{id = RoleId}) ->
    arena_champion_mgr:apply({arena_champion, push_role_pk_log, [{RoleId, get('@conn_pid')}]}),
    ok;

%% 获取32强信息
handle(20260, {}, _Role) ->
    {reply, {[{Group, arena_champion_lib:get_ext({champion_32, Group}, [])} || Group <- lists:seq(1,4)]}};

%% 获取4强信息
handle(20261, {}, _Role) ->
    {reply, {arena_champion_lib:get_ext(champion_4, [])}};

%% @doc 获取当前32/4强竞猜位置信息
handle(20262, {}, _Role) ->
    arena_champion_mgr:apply({arena_champion, push_guess_pos, [get('@conn_pid')]}),
    ok;

%% @doc 获取当前32/4强位置对战信息
handle(20263, {Group, Pos}, _Role) ->
    arena_champion_mgr:apply({arena_champion, push_pos_pk, [{get('@conn_pid'), Group, Pos}]}),
    ok;

%% 获取前三名玩家信息
handle(20280, {}, Role) ->
    L = arena_champion_lib:get_ext(rank_top, []),
    CliL = [{R, get_worship(TarRoleId), role_misc:worship_status(Role, TarRoleId)} || R = #arena_champion_role{id = TarRoleId} <- L],
    {reply, {CliL}};

%% 获取排行榜信息
handle(20281, {}, Role = #role{id = RoleId, max_power = MaxPower2}) ->
    {MyRank, MyPower} = case arena_champion_lib:get_role(RoleId) of
        {ok, #arena_champion_role{rank = Rank1, max_power = MaxPower1}} -> {Rank1, MaxPower1};
        _ -> {0, MaxPower2}
    end,
    Worship = var:get_role_var(RoleId, other, ?var_role_var_worship, 0),
    %% L = arena_champion_lib:get_ext(rank_list, []),
    L = arena_champion_lib:list_rank(100),
    CliL = [{R, get_worship(TarRoleId), role_misc:worship_status(Role, TarRoleId)} || R = #arena_champion_role{id = TarRoleId} <- L],
    {reply, {MyRank, Worship, MyPower, CliL}};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.

%% @doc 获取点赞数
get_worship({Id, <<>>}) -> 11 + Id rem 50;
get_worship(RoleId) ->
    var:get_role_var(RoleId, other, ?var_role_var_worship, 0).
    
