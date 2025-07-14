%%----------------------------------------------------
%% 世界BOSS管理进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(world_boss_mgr).
-behaviour(gen_server).
-export([get_boss/1, list_boss/0, ref_boss/1, boss_rank/1, sync_hurt/2, boss_die/1]).
-export([reload/0, info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("role.hrl").
-include("boss.hrl").
-include("log.hrl").
-include("trigger.hrl").

%% @doc 获取指定BOSS信息
-spec get_boss(pos_integer()) -> {ok, #world_boss{}}.
get_boss(BossId) ->
    [B] = ets:lookup(world_boss, BossId),
    {ok, B}.

%% @doc 获取所有世界BOSS信息
-spec list_boss() -> [#world_boss{}].
list_boss() ->
    ets:tab2list(world_boss).

%% @doc 刷新BOSS
-spec ref_boss(BossId::pos_integer()) -> ok | {false, binary()}.
ref_boss(BossId) ->
    call({ref_boss, BossId}).

%% @doc BOSS伤害排行榜
-spec boss_rank(BossId::pos_integer()) -> {ok, list()}.
boss_rank(BossId) ->
    call({boss_rank, BossId}).

%% @doc BOSS死亡
-spec boss_die(pos_integer()) -> ok.
boss_die(BossId) ->
    info({boss_die, BossId}).

%% @doc 伤害信息同步
-spec sync_hurt(BossId::pos_integer(), #world_boss_role{}) -> ok. 
sync_hurt(BossId, R) ->
    info({sync_hurt, BossId, R}).

%% @doc 重载世界BOSS
reload() -> info(reload).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    dets:open_file(world_boss, [{file, "./dets/world_boss.dets"}, {keypos, #world_boss.id}, {type, set}]),
    ets:new(world_boss, [set, named_table, public, {keypos, #world_boss.id}]),
    load_data(boss_data:list_world_boss()),
    dets:traverse(world_boss,
        fun(#world_boss{id = Id}) ->
            case lists:member(Id, boss_data:list_world_boss()) of
                false -> dets:delete(world_boss, Id);
                _ -> ok
            end
        end
    ),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

%% 刷新BOSS
handle_call({ref_boss, BossId}, _Form, State) ->
    Reply = 
    case get_boss(BossId) of 
        {ok, Boss = #world_boss{ref_time = RefTime}} when RefTime > 0 -> 
            ?INFO("刷新BOSS:~w", [BossId]),
            do_ref_boss(Boss),
            ok;
        _ ->
            {false, ?T("Boss不需要刷新")}
    end,
    {reply, Reply, State};

%% 获取BOSS伤害排行榜
handle_call({boss_rank, BossId}, _Form, State) ->
    {reply, {ok, get(BossId)}, State};

handle_call(_Request, _From, State) ->
    {reply, false, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 重置BOSS
handle_info(reload, State) ->
    [init_boss(#world_boss{id = BossId}) || BossId <- boss_data:list_world_boss(), not ets:member(world_boss, BossId)],
    {noreply, State};

%% BOSS伤害信息同步
handle_info({sync_hurt, BossId, RealHurt}, State) ->
    try 
        do_sync_hurt(BossId, RealHurt)
    catch
        X:E -> ?ERR("BOSS[~w]伤害信息同步出错:~w ~w", [BossId, X, E])
    end,
    {noreply, State};

%% BOSS死亡处理
handle_info({boss_die, BossId}, State) ->
    ?INFO("接收到BOSS死亡信息:~w", [BossId]),
    util:set_timer({boss_reward_timer, BossId}, 10, {boss_reward, BossId}),
    {noreply, State};

%% BOSS结算处理
handle_info({boss_reward, BossId}, State) ->
    try 
        boss_reward(BossId)
    catch
        X:E -> ?ERR("BOSS[~w]奖励发放错:~w ~w ~w", [BossId, X, E, erlang:get_stacktrace()])
    end,
    {noreply, State};

%% 刷新BOSS
handle_info({ref_boss, BossId}, State) ->
    case catch get_boss(BossId) of 
        {ok, Boss = #world_boss{}} -> 
            do_ref_boss(Boss);
        _ -> ?ERR("boss信息[~w]不存在", [BossId])
    end,
    {noreply, State};

%% 推送BOSS信息
handle_info({push_boss, BossId}, State) ->
    {ok, Boss} = get_boss(BossId),
    push_boss(Boss),
    {noreply, State};

handle_info(_Info, State) ->
    ?ERR("接收到错误信息:~w", [_Info]),
    {noreply, State}.

terminate(_Reason, _State) ->
    [save_boss(B) || B <- ets:tab2list(world_boss)],
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% @doc 保存世界BOSS信息
save_boss(B = #world_boss{id = BossId}) ->
    dets:insert(world_boss, B#world_boss{role_list = get(BossId)}).

%% @doc 加载数据
load_data([]) -> ok;
load_data([BossId | T]) ->
    case dets:lookup(world_boss, BossId) of
        [B = #world_boss{role_list = RoleList, hp = Hp, ref_time = RefTime}] ->
            if
                RefTime > 0 ->
                    util:set_timer({ref_boss_timer, BossId}, max(20, RefTime - date:unixtime()), {ref_boss, BossId});
                Hp =< 0 ->
                    util:set_timer({boss_reward_timer, BossId}, 60, {boss_reward, BossId});
                true -> pass
            end,
            put(BossId, RoleList),
            ets:insert(world_boss, B#world_boss{role_list = []});
        [] ->
            init_boss(#world_boss{id = BossId})
    end,
    load_data(T).

%% @doc 初始化世界BOSS信息
init_boss(B = #world_boss{id = BossId}) ->
    HpMax = unit_monster:get_boss_hp_max(BossId),
    ?INFO("初始化世界BOSS:~w hp_max:~w", [BossId, HpMax]),
    WB = B#world_boss{hp = HpMax, hp_max = HpMax, start_time = date:unixtime(), rnum = 0, ref_time = 0},
    ets:insert(world_boss, WB),
    put(BossId, []),
    push_boss(WB),
    util:unset_timer({ref_boss_timer, BossId}),
    WB.

%% @doc 刷新BOSS处理
do_ref_boss(Boss = #world_boss{id = BossId}) ->
    init_boss(Boss),
    role_group:apply(world, {fun(R = #role{m_boss = #m_boss{world_remind = RemindL}}) ->
         case lists:member(BossId, RemindL) of 
             true ->
                 notice_below:send(R, world_boss, [{1,BossId}], []),
                 ok;
             _ -> ok
         end
    end}),
    #world_boss_data{lev = BossLev, name = BossName} = boss_data:get_world_boss(BossId),
    NoticeMsg = color:msg(?T("~ts级世界Boss-~ts重新出现了，吹响集结号角，战胜Boss赢取丰富奖励"), [{green, BossLev}, {green, BossName}]),
    notice:broadcast(rumor_left_top, NoticeMsg),
    ok.

%% @doc 同步血量
do_sync_hurt(BossId, R = #world_boss_role{id = RoleId, hurt = AddHurt}) ->
    RL = get(BossId),
    NewR = 
    case lists:keyfind(RoleId, #world_boss_role.id, RL) of 
        #world_boss_role{hurt = OldHurt} -> R#world_boss_role{hurt = OldHurt + AddHurt};
        _ -> 
            ets:update_counter(world_boss, BossId, {#world_boss.rnum, 1}),
            R
    end,
    NewRL = list_util:add_sort(RL, NewR, [#world_boss_role.hurt], #world_boss_role.id), %% 倒序让条件相同情况下 先上榜在前
    put(BossId, NewRL),
    util:set_ms_timer({check_timer, {push_boss_timer, BossId}}, 2000, {push_boss, BossId}).

%% BOSS结算处理
boss_reward(BossId) ->
    ?INFO("接收到BOSS结算信息:~w", [BossId]),
    RL = [R | _] = get(BossId),
    {ok, Boss = #world_boss{kill_log = KillLog}} = get_boss(BossId),
    Now = date:unixtime(),
    NewKillLog = lists:sublist([R#world_boss_role{time = Now} | KillLog], 5),
    do_boss_reward(RL, Boss, 1),
    #world_boss_data{ref_time = RefTime} = boss_data:get_world_boss(BossId),
    NewBoss = Boss#world_boss{ref_time = Now + RefTime, hp = 0, kill_log = NewKillLog},
    ets:insert(world_boss, NewBoss),
    util:set_timer({ref_boss_timer, BossId}, RefTime, {ref_boss, BossId}),
    push_boss(NewBoss),
    ok.
do_boss_reward([], _Boss, _Rank) ->
    ok;
do_boss_reward([#world_boss_role{id = RoleId, name = Name, lev = Lev, hurt = Hurt} | T], Boss = #world_boss{id = BossId, hp_max = HpMax}, Rank) ->
    ?INFO("角色[~ts]Boss[~w]伤害:~w/~w 排名:~w", [Name, BossId, Hurt, HpMax, Rank]),
    case boss_data:world_rank_reward({BossId, Rank}) of 
        Data = #{} ->
            BaseItems = maps:get(base_items, Data, []),
            PerItems = maps:get(per_items, Data, []),
            DropIds = maps:get(drop_ids, Data, []),
            {DropItems, _NoticeItems, _NoticeMsg} = drop_lib:common_drop_items({RoleId,Name,0,Lev}, DropIds),
            PerItems1 = [{Bid,round(Num*Hurt/HpMax)} || {Bid, Num} <- PerItems],
            Items0 = item_lib:merge(PerItems1, BaseItems),
            Items = item_lib:merge(item_lib:to_cli_items2(DropItems), Items0),
            #world_boss_data{name = BossName} = boss_data:get_world_boss(BossId),
            mail:send(RoleId, {?T("世界Boss奖励"), color:msg(?T("您在挑战世界Boss~ts中累计输出第~ts名，获得以下奖励"), [{green, BossName}, {green,Rank}]), items, Items, ?mail_remark_world_boss});
        _ -> skip 
    end,
    do_boss_reward(T, Boss, Rank + 1).

%% 通知客户端更新BOSS信息
push_boss(#world_boss{id = BossId, rnum = RNum, hp = Hp, hp_max = HpMax, ref_time = RefTime}) ->
    util:unset_timer({push_boss_timer, BossId}),
    role_group:pack_send(world, 20536, {BossId, RNum, max(0, Hp), HpMax, RefTime}).
