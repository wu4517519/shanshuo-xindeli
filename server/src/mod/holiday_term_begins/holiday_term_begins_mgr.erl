%%----------------------------------------------------
%  开学副本管理进程
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_term_begins_mgr).
-behaviour(gen_server).
-record(state, {next_rank = 1}).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    check_status/0
    ,get_boss/1
    ,get_boss_info/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_term_begins.hrl").
-include("cluster.hrl").
-include("combat.hrl").
-include("log.hrl").
-include("mail.hrl").
-include("holiday.hrl").
-include("rank.hrl").

%% @doc 检查活动状态
check_status() ->
    case sys_env:get(term_begins_group_status) of
        undefined ->  %% 每次启动的时候，可能刚开启活动，这是需要进行分组，但可能跨服还没开启，所以让启动进程过几分钟再去分组
            skip;
        _ ->
            ?MODULE ! {get_group}
    end.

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

    %% 试卷数据
    d_ets_lib:new_d_ets(term_begins_paper, "dets/term_begins_paper.dets", 1, set),
    d_ets_lib:load_dets_to_ets(term_begins_paper, undefined),

    %% BOSS数据
    d_ets_lib:new_d_ets(holiday_term_begins_boss, "dets/holiday_term_begins_boss.dets", #holiday_term_begins_boss.id, set),
    d_ets_lib:load_dets_to_ets(holiday_term_begins_boss, undefined),

    %% 排行榜
    d_ets_lib:new_d_ets(term_begins_role, "dets/term_begins_role.dets", #holiday_term_begins_boss_rank_role.r_id, set),
    d_ets_lib:load_dets_to_ets(term_begins_role, undefined),

    util:set_timer(update_rank_timer, util:rand(300, 540), update_save),

    ets:new(term_begins_rank, [set, named_table, public, {keypos, #holiday_term_begins_boss_rank.rank}]),
    ets:new(term_begins_update, [set, named_table, public, {keypos, 1}]),

    Fun = fun(#holiday_term_begins_boss_rank_role{r_id = RoleId, rank = Rank, all_dps = AllDps}, Rank1) ->
        case Rank > 0 of
            true -> ets:insert(term_begins_rank, #holiday_term_begins_boss_rank{rank = Rank, id = RoleId, all_dps = AllDps});
            _ -> skip
        end,
        max(Rank, Rank1)
    end,
    NextRank = ets:foldl(Fun, 0, term_begins_role) + 1,

    State = #state{next_rank = NextRank},
    set_time_1(),     %% 活动开始前读取跨服分组情况
    set_time_2(),     %% 活动结束后清空当期数据
    init_boss_timer(),  %% 初始化活动BOSS的数据
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(Request, From, State) ->
    case catch do_handle_call(Request, From, State) of
        {reply, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Request, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Request]), _Reason),
            {reply, {false, ?T("执行出错")}, State}
    end.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(Info, State) ->
    case catch do_handle_info(Info, State) of
        {noreply, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Info, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Info]), _Reason),
            {noreply, State}
    end.

terminate(_Reason, _State) ->
    d_ets_lib:save(term_begins_role),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 执行同步方法
do_handle_call({apply, M, F, A}, _From, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {reply, {false, ?T("执行错误")}, State}
    end;
do_handle_call({get_paper_count_per, Name, All}, _From, State) ->
    Return = case ets:lookup(term_begins_paper, Name) of
        [{Name, Count} | _] ->
            Per = trunc((Count/All)*1000),
            {Count, Per};
        _ ->
            {0, 0}
    end,
    {reply, Return, State};
do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%% 执行异步方法
do_handle_info({apply, M, F, A}, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {noreply, State}
    end;
do_handle_info({commit_paper, Name, Num, RolePid}, State) ->
    case ets:lookup(term_begins_paper, Name) of
        [{Name, OldNum} | _] ->
            d_ets_lib:save_d_ets(term_begins_paper, {Name, OldNum + Num});
        _ ->
            d_ets_lib:save_d_ets(term_begins_paper, {Name, Num})
    end,
    role_lib:cast(by_pid, RolePid, {holiday_term_begins, push, []}),
    {noreply, State};
do_handle_info({add_dps, Dps, BossDpsList, RolePid}, State) ->
    case get_boss_info(0) of
        Boss = #holiday_term_begins_boss{is_kill = ?true, dps = AllDps} ->  %% 已领取击杀奖励的，则只统计伤害
            NewBoss = Boss#holiday_term_begins_boss{dps = AllDps + Dps},
            d_ets_lib:save_d_ets(holiday_term_begins_boss, NewBoss);
        Boss = #holiday_term_begins_boss{boss_hp = BossHp, dps = AllDps, is_kill = ?false, kill_reward = KillReward, paper_num = PaperNum} ->
            NewBossHp = merge_hp(BossDpsList, BossHp),
            case lists:filter(fun({_, HpTemp, _}) -> HpTemp>0 end, NewBossHp) of
                [] -> %% BOSS已被击杀
                    NewBoss = Boss#holiday_term_begins_boss{boss_hp = NewBossHp, dps = AllDps + Dps, is_kill = ?true, paper_num = PaperNum + 1},
                    kill_reward(1, KillReward),
                    ?INFO("开学季BOSS被击杀，当前状态:~w, 参与人数:~w", [NewBoss, holiday_term_begins_boss:max_rank()]),
                    ?DEBUG("增加的BOSS伤害~w，剩余血量~w", [BossDpsList, NewBossHp]),
                    d_ets_lib:save_d_ets(holiday_term_begins_boss, NewBoss);
                _ ->
                    NewBoss = Boss#holiday_term_begins_boss{boss_hp = NewBossHp, dps = AllDps + Dps, paper_num = PaperNum + 1},
                    ?DEBUG("增加的BOSS伤害~w，剩余血量~w", [BossDpsList, NewBossHp]),
                    d_ets_lib:save_d_ets(holiday_term_begins_boss, NewBoss)
            end,
            ok;
        _ ->
            ?ERR("居然没有找到开学活动BOSS"),
            skip
    end,
    role_lib:cast(by_pid, RolePid, {holiday_term_begins, push, []}),
    {noreply, State};
%% 匹配BOSS难度
do_handle_info({update_rank, RankRole = #holiday_term_begins_boss_rank_role{r_id = RoleId}}, State = #state{next_rank = NextRank}) ->
    Now = date:unixtime(),
    Info = sys_env:get(holiday_term_begins_boss_info, #{}),
    EndTime = maps:get(reward_time, Info, 0),
    case EndTime > Now of
        true -> %% 未结算奖励的时候可以上榜
            case holiday_term_begins_boss:get_role(RoleId) of
                {ok, #holiday_term_begins_boss_rank_role{rank = OldRank}} ->
                    NewRankRole = RankRole#holiday_term_begins_boss_rank_role{rank = OldRank},
                    do_update_rank(NewRankRole),
                    role_lib:cast(by_id, RoleId, {holiday_term_begins, push_base, []}),
                    {noreply, State};
                false -> %% 之前没有记录过
                    NewRankRole = RankRole#holiday_term_begins_boss_rank_role{rank = NextRank},
                    do_update_rank(NewRankRole),
                    role_lib:cast(by_id, RoleId, {holiday_term_begins, push_base, []}),
                    {noreply, State#state{next_rank = NextRank + 1}}
            end;
        _ ->
            {noreply, State}
    end;
%% 定时保存处理
do_handle_info(update_save, State) ->
    ?DEBUG("开学BOSS数据保存:~w", [ets:info(term_begins_update, size)]),
    catch do_save_update(ets:tab2list(term_begins_update)),
    ets:delete_all_objects(term_begins_update),
    util:set_timer(update_rank_timer, util:rand(300, 540), update_save),
    {noreply, State};
do_handle_info({get_group}, State) ->
    ?INFO("开始分配组"),
    sys_env:set(term_begins_group_status, ok),
    catch cluster_group:handle_repair(),
    get_cluster_group(),
    {noreply, State};
do_handle_info({clear_data}, State) ->
    ?INFO("清空本轮BOSS数据"),
    log_rank:save(?rank_begin_terms_boss),
    d_ets_lib:clear_d_ets(term_begins_paper),
    d_ets_lib:clear_d_ets(holiday_term_begins_boss),
    d_ets_lib:clear_d_ets(term_begins_role),
    ets:delete_all_objects(term_begins_rank),
    ets:delete_all_objects(term_begins_update),
    set_time_2(),     %% 下期活动结束后清数据
    sys_env:del(holiday_term_begins_boss_info),
    init_boss_timer(),
    {noreply, State#state{next_rank = 1}};
do_handle_info(upload_data, State) ->     %% 上传数据到主服
    ?INFO("开学季BOSS上传数据"),
    ActNum = get_alive_num(),
    WorldLev = world_lev:get_world_lev(),
    SrvId = sys_env:get(server_id),
    holiday_term_begins_boss:send_info(?MODULE, info, [{receive_data, SrvId, ActNum, WorldLev}]),
    {noreply, State};
do_handle_info({receive_data, SrvId, ActNum, WorldLev}, State) ->     %% 上传数据到主服
    ?INFO("开学季BOSS接受数据 ~w ~w ~w", [SrvId, ActNum, WorldLev]),
    List = sys_env:get(term_match_boss_list, []),
    NewList = lists:keystore(SrvId, 1, List, {SrvId, ActNum, WorldLev}),
    sys_env:save(term_match_boss_list, NewList),
    {noreply, State};
do_handle_info(match_boss, State) ->     %% 匹配BOSS
    ?INFO("开学季BOSS匹配"),
    case is_main() of
        true ->
            case parse_time_2(holiday_term_begins_data:round_list(), date:unixtime(), []) of
                [{Round, _, BossEndTime} | _] ->
                    case holiday_term_begins_mgr:get_boss_info(0) of
                        #holiday_term_begins_boss{boss_endtime = BossEndTime} ->
                            ?INFO("本轮已匹配过BOSS，不再进行匹配"),
                            skip;
                        _ ->
                            case sys_env:get(term_match_boss_list) of
                                List = [_ | _] ->
                                    Len = length(List),
                                    ActNum = max(200, lists:sum([ActNumT || {_, ActNumT, _} <- List])),
                                    WorldLev = lists:sum([WorldLevT || {_, _, WorldLevT} <- List]),
                                    AvgWorldLev = max(51, WorldLev div Len),
                                    {UnitId, BossId, FightAward, HitAward, Coe} = holiday_term_begins_data:match_boss({Round, AvgWorldLev}),
                                    BaseHpMax = unit_monster:get_boss_hp_max(UnitId),
                                    PaperNum = case ets:lookup(term_begins_paper, paper_count) of
                                                   [{_, PaperNumT}] -> PaperNumT;
                                                   _ -> 0
                                               end,
                                    HitRate0 = min(100, util:round(PaperNum * 100 / holiday_term_begins_data:get_const(collection_quantity))),
                                    HitRate = HitRate0 * holiday_term_begins_data:get_const(damage),
                                    HpMax = util:round(BaseHpMax * Coe * (1 + HitRate / 100) * ActNum),   %% boss的血量=配置怪物的血量*世界等级系数*伤害buff*活跃人数
                                    BossHp = case unit_monster:gen_fight_objects(20,UnitId) of
                                                 [] -> [];
                                                 [DefendList | _] -> [{MonBid, HpMax, HpMax}||#fight_object{object_bid = MonBid}<-DefendList]
                                             end,
                                    NewBoss = #holiday_term_begins_boss{boss_endtime = BossEndTime, boss_id = BossId, unit_id = UnitId, boss_hp = BossHp, buff_lev = HitRate, reward = FightAward, kill_reward = HitAward},
                                    d_ets_lib:save_d_ets(holiday_term_begins_boss, NewBoss),
                                    ?INFO("世界BOSS匹配的数据 ~w, 活跃人数 ~w, 平均世界等级 ~w, 上交试卷 ~w", [NewBoss, ActNum, AvgWorldLev, PaperNum]),
                                    ok;
                                _ ->
                                    ?INFO("居然没有采集到活跃数据，凭空生成BOSS"),
                                    ActNum = max(80, get_alive_num()),
                                    AvgWorldLev = max(51, world_lev:get_world_lev()),
                                    {UnitId, BossId, FightAward, HitAward, Coe} = holiday_term_begins_data:match_boss({Round, AvgWorldLev}),
                                    BaseHpMax = unit_monster:get_boss_hp_max(UnitId),
                                    PaperNum = case ets:lookup(term_begins_paper, paper_count) of
                                                   [{_, PaperNumT}] -> PaperNumT;
                                                   _ -> 0
                                               end,
                                    HitRate0 = min(100, util:round(PaperNum * 100 / holiday_term_begins_data:get_const(collection_quantity))),
                                    HitRate = HitRate0 * holiday_term_begins_data:get_const(damage),
                                    HpMax = util:round(BaseHpMax * Coe * (1 + HitRate / 100) * ActNum),   %% boss的血量=配置怪物的血量*世界等级系数*伤害buff*活跃人数
                                    BossHp = case unit_monster:gen_fight_objects(20,UnitId) of
                                                 [] -> [];
                                                 [DefendList | _] -> [{MonBid, HpMax, HpMax}||#fight_object{object_bid = MonBid}<-DefendList]
                                             end,
                                    NewBoss = #holiday_term_begins_boss{boss_endtime = BossEndTime, boss_id = BossId, unit_id = UnitId, boss_hp = BossHp, buff_lev = HitRate, reward = FightAward, kill_reward = HitAward},
                                    d_ets_lib:save_d_ets(holiday_term_begins_boss, NewBoss),
                                    ?INFO("本服世界BOSS匹配的数据 ~w, 活跃人数 ~w, 平均世界等级 ~w, 上交试卷 ~w", [NewBoss, ActNum, AvgWorldLev, PaperNum]),
                                    ok
                            end
                    end;
                _ ->
                    ?ERR("当前不存在可匹配开学BOSS的周期")
            end;
        _ ->
            ?INFO("不满足条件，不进行开学季boss匹配"),
            skip
    end,
    {noreply, State};
do_handle_info({gm_match_boss, Round, ActNum, WorldLev, PaperNum}, State) ->     %% GM匹配BOSS
    ?INFO("GM命令BOSS匹配"),
    {UnitId, BossId, FightAward, HitAward, Coe} = holiday_term_begins_data:match_boss({Round, WorldLev}),
    BaseHpMax = unit_monster:get_boss_hp_max(UnitId),
    HitRate0 = min(100, util:round(PaperNum * 100 / holiday_term_begins_data:get_const(collection_quantity))),
    HitRate = HitRate0 * holiday_term_begins_data:get_const(damage),
    HpMax = util:round(BaseHpMax * Coe * (1 + HitRate / 100) * ActNum),   %% boss的血量=配置怪物的血量*世界等级系数*伤害buff*活跃人数
    BossHp = case unit_monster:gen_fight_objects(20,UnitId) of
                 [] -> [];
                 [DefendList | _] -> [{MonBid, HpMax, HpMax}||#fight_object{object_bid = MonBid}<-DefendList]
             end,
    NewBoss = #holiday_term_begins_boss{boss_id = BossId, unit_id = UnitId, boss_hp = BossHp, buff_lev = HitRate, reward = FightAward, kill_reward = HitAward},
    d_ets_lib:save_d_ets(holiday_term_begins_boss, NewBoss),
    ?INFO("生成BOSS血量 ~w ~w ", [UnitId, BossHp]),
    {noreply, State};
do_handle_info(reward_round, State) ->     %% 开学季结算奖励
    case is_main() of
        true ->
            MaxRank0 = holiday_term_begins_boss:max_rank(),
            MaxRank = max(100, MaxRank0),
            ?INFO("开学季BOSS结算奖励， 最大数量 ~w", [MaxRank]),
            season_reward(1, MaxRank);
        _ ->
            ?INFO("BOSS非启动服不进行结算奖励"),
            skip
    end,
    {noreply, State};
do_handle_info({notice_donate, Round}, State) ->     %% 定时提醒捐献
    ?INFO("开学季BOSS提醒捐献"),
    case holiday_lib:get_open_holiday(?hd_97008_func_term_begins) of
        #holiday{condition = Conds} ->
            EndTime = date:unixtime() + ?hour_s(12),
            mail:global_send(#gmail{id = {term_begins_notice, Round}, end_time = EndTime, subject = ?T("开学季BOSS提醒"), content = ?T("尊敬的冒险者大人，开学季·世界BOSS大挑战还有12小时就要开启了，届时您手中剩余的“满分试卷”将不能再进行捐献，请您尽快捐献以免造成损失"), conds = Conds});
        _ ->
            skip
    end,
    {noreply, State};
do_handle_info(_Info, State) ->
    {noreply, State}.

%% 读取分组情况时间
set_time_1() ->
    case sys_env:get(term_begins_group_status) of
        undefined ->
            util:set_timer(first_group_timer, ?minu_s(6), {get_group});
        _ ->
            skip
    end.

%% 活动结束后清空当期数据
set_time_2() ->
    Now = date:unixtime(),
    case parse_time_2(holiday_term_begins_data:round_list(), Now, []) of
        [{_, _, EndTime} | _] ->
            Time = EndTime - Now,
            util:set_timer(clear_data, Time, {clear_data});
        _ ->
            skip
    end.

parse_time_2([], _Now, Acc) ->
    lists:sublist(lists:keysort(3, Acc), 1);
parse_time_2([{Round, StartTime, EndTime} | Other], Now, Acc) ->
    Time1 = date:parse_time(StartTime) - holiday_mgr:get_holiday_sec(),
    Time2 = date:parse_time(EndTime) - holiday_mgr:get_holiday_sec(),
    case Now < Time2 of
        true ->
            parse_time_2(Other, Now, [{Round, Time1, Time2} | Acc]);
        _ ->
            parse_time_2(Other, Now, Acc)
    end.

%% 获取当前的轮次
is_open_time([], _Now) ->
    false;
is_open_time([{Round, StartTime, EndTime} | Other], Now) ->
    Time1 = date:parse_time(StartTime) - holiday_mgr:get_holiday_sec(),
    Time2 = date:parse_time(EndTime) - holiday_mgr:get_holiday_sec(),
    case Now >= Time1 andalso Now =< Time2  of
        true -> {true, Round};
        _ ->
            is_open_time(Other, Now)
    end.

%% 生成BOSS相关定时器
init_boss_timer() ->
    Now = date:unixtime(),
    case sys_env:get(holiday_term_begins_boss_info) of
         Info when is_map(Info)->
             set_boss_timer(Info);
        _ ->
            case parse_time_2(holiday_term_begins_data:round_list(), Now, []) of
                [{Round, _, EndTime} | _] ->
                    NoticeTime = EndTime - ?day_s(2) - ?hour_s(12),  %% 在BOSS开启前12小时发提醒邮件
                    RewardTime = EndTime - ?minu_s(30),  %% 在活动结束前30分钟结算奖励
                    MatchTime = EndTime - ?day_s(2),  %% BOSS开启前是匹配时间
                    UpLoadTime = MatchTime - util:rand(120, 300),  %% 在匹配前提前2~5分钟上传数据
                    Info = #{notice_time => NoticeTime, reward_time => RewardTime, match_time => MatchTime, upload_time => UpLoadTime, round => Round},
                    sys_env:save(holiday_term_begins_boss_info, Info),
                    set_boss_timer(Info),
                    ok;
                _ ->
                    skip
            end
    end.

set_boss_timer(#{reward_time := RewardTime, match_time := MatchTime, upload_time := UpLoadTime}) ->
    Now = date:unixtime(),
    if
        RewardTime > Now -> util:set_timer(reward_timer, RewardTime - Now, reward_round);
        true -> skip
    end,
    if
        MatchTime > Now -> util:set_timer(match_timer, max(1, MatchTime - Now - 10), match_boss);  %% 提前几秒钟匹配
        true -> skip
    end,
    if
        UpLoadTime > Now -> util:set_timer(upload_timer, UpLoadTime - Now, upload_data);
        true -> skip
    end;
set_boss_timer(_ERR) ->
    ?ERR("设置活动BOSS定时器有误 ~w", [_ERR]),
    skip.

%% 保存活动开启时的分组（顺序分组）情况
get_cluster_group() ->
    case holiday_lib:get_open_holiday(?hd_97008_func_term_begins) of
        #holiday{camp_id = CampId} ->
            case is_open_time(holiday_term_begins_data:round_list(), date:unixtime()) of
                {true, Round} ->
                    case sys_env:get(term_begins_round, {0, 0}) of
                        {CampId, Round} ->
                            ?INFO("本开学季BOSS已执行过分组 ~w", [{CampId, Round}]);
                        _ ->
                            sys_env:save(term_begins_round, {CampId, Round}),
                            case sys_env:get(term_main_srv) of
                                _undefined ->  %% 从来没有分组过，才需要分组判断，因为顺序分组分组后不会做改变
                                    case cluster_group:get_group() of
                                        {true, #cross_group{main = MainSrvId}} ->
                                            sys_env:save(term_main_srv, MainSrvId);
                                        _ ->
                                            sys_env:save(term_main_srv, undefined)
                                    end;
                                _ ->
                                    skip
                            end
                    end;
                _ ->
                    ?INFO("开学季BOSS在没有开活动的时候还想重新分组，两边配表不一致"),
                    skip
            end;
        _ ->
            skip
    end.

%% 获取BOSS信息
-spec get_boss(pos_integer()) -> false | #holiday_term_begins_boss{}.
get_boss(Id) ->
    case holiday_term_begins_boss:send_call(?MODULE, get_boss_info, [Id]) of
        Boss = #holiday_term_begins_boss{} ->
            Boss;
        _ ->
            false
    end.

%% 获取BOSS信息
-spec get_boss_info(pos_integer()) -> false | {ok, #holiday_term_begins_boss{}}.
get_boss_info(Id) ->
    case catch ets:lookup(holiday_term_begins_boss, Id) of
        [Boss = #holiday_term_begins_boss{}] -> Boss;
        _ -> false
    end.

%% 合并血量
merge_hp([], BossHp) ->
    BossHp;
merge_hp([{MonId, Dps} | Other], BossHp) ->
    case lists:keyfind(MonId, 1, BossHp) of
        false ->
            ?ERR("开学季副本在合并血量的时候出现不存在的怪物ID ~w", [MonId]),
            merge_hp(Other, BossHp);
        {_, Hp, HpMax} ->
            NewHp = max(0, Hp - Dps),
            NewBossHp = lists:keyreplace(MonId, 1, BossHp, {MonId, NewHp, HpMax}),
            merge_hp(Other, NewBossHp)
    end.

%% 更新排行榜
do_update_rank(#holiday_term_begins_boss_rank{rank = Rank, id = RoleId}) when Rank =< 0->
    ?ERR("~w的开学季排行居然突破了0 ~w", [RoleId, Rank]),
    skip;
do_update_rank(BossRankRole = #holiday_term_begins_boss_rank_role{rank = 1, r_id = RoleId, all_dps = AllDps}) ->
    ets:insert(term_begins_rank, #holiday_term_begins_boss_rank{rank = 1, id = RoleId, all_dps = AllDps}),
    ets:insert(term_begins_role, BossRankRole),
    ets:insert(term_begins_update, {RoleId}),
    ok;
do_update_rank(BossRankRole = #holiday_term_begins_boss_rank_role{rank = Rank, r_id = RoleId, all_dps = AllDps}) -> %% 加分 排名向上尝试
    case ets:lookup(term_begins_rank, Rank - 1) of
        [#holiday_term_begins_boss_rank{id = RoleId2, all_dps = AllDps2}] when AllDps > AllDps2 ->
            ets:insert(term_begins_rank, #holiday_term_begins_boss_rank{rank = Rank, id = RoleId2, all_dps = AllDps2}),
            ets:update_element(term_begins_role, RoleId2, {#holiday_term_begins_boss_rank_role.rank, Rank}),
            ets:insert(term_begins_update, {RoleId2}),
            do_update_rank(BossRankRole#holiday_term_begins_boss_rank_role{rank = Rank - 1});
        _ ->
            ets:insert(term_begins_rank, #holiday_term_begins_boss_rank{rank = Rank, id = RoleId, all_dps = AllDps}),
            ets:insert(term_begins_role, BossRankRole),
            ets:insert(term_begins_update, {RoleId}),
            ok
    end.

%% 保存变化数据
do_save_update([]) -> skip;
do_save_update([{RoleId} | T]) ->
    case holiday_term_begins_boss:get_role(RoleId) of
        {ok, BossRankRole} ->
            dets:insert(term_begins_role, BossRankRole);
        _ -> skip
    end,
    do_save_update(T).

%% @doc 获取本服活跃人数
get_alive_num() ->
    MinLev = 10,
    LimitDday = 2,
    LimitTime = date:unixtime() - ?day_s(LimitDday),
    case db:get_one("select count(*) from role where lev >= ? and (logout_time > ? or login_time > ?)", [MinLev, LimitTime, LimitTime], 60000) of
        {ok, Num} -> Num;
        _ -> 0
    end.

%% @doc 击杀奖励发放
kill_reward(Rank, Items) ->
    case holiday_term_begins_boss:rank_roleid(Rank) of
        null ->
            ?INFO("开学季击杀奖励在~w名停了下来", [Rank]),
            skip;
        RoleId when is_tuple(RoleId) ->
            mail:send(RoleId, {?T("开学季BOSS击杀奖励"), ?T("尊敬的冒险者大人，开学季活动的世界BOSS已被击败，为表彰您在活动中顽强拼搏奋勇作战，特为您发以下奖励以资鼓励！"), items, Items, ?LS("开学季BOSS击杀")}),
            kill_reward(Rank + 1, Items);
        _ ->
            ?INFO("开学季击杀奖励在~w名停了下来", [Rank]),
            skip
    end.

%% @doc 结算奖励发放
season_reward(Rank, MaxRank) ->
    case holiday_term_begins_boss:rank_role(Rank) of
        {ok, #holiday_term_begins_boss_rank_role{r_id = RoleId, all_dps = AllDps}} ->
            RankPer = util:uceil(Rank * 100 / MaxRank),
            case holiday_term_begins_data:rank_reward(RankPer) of
                Items = [_ | _] ->
                    mail:send(RoleId, {?T("开学季BOSS结算"), color:msg(?T("尊敬的冒险者大人，您在开学季·BOSS大挑战活动中造成了~ts的伤害，取得了伤害前~ts%的优异成绩，为您发放以下奖励，以此来纪念这充满荣耀的时刻！"), [{green,AllDps}, {green,RankPer}]), items, Items, ?LS("开学季BOSS结算")}),
                    season_reward(Rank + 1, MaxRank);
                _ ->
                    ?INFO("开学季奖励在~w名停了下来,总~w名", [Rank, MaxRank]),
                    skip
            end;
        _ ->
            ?INFO("开学季奖励在~w名停了下来,总~w名", [Rank, MaxRank]),
            skip
    end.

%% 是否主服则执行
is_main() ->
    case sys_env:get(platform) of
        "symix" -> true;
        "symix2" -> true;
        _ ->
            SrvId = sys_env:get(server_id),
            case sys_env:get(term_main_srv) of
                undefined -> %% 本地版
                    true;
                #srv{id = SrvId} -> true;  %% 服务器相同，是主服
                _ -> false
            end
    end.
