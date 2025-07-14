%%----------------------------------------------------
%% 情人节大作战
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_valentines).
-export([
    init/0
    ,repair_data/1
    ,zero_flush/1
    ,login/1
    ,push_base_info/1
    ,point/1
    ,get_reward/2
    ,donate/3
    ,get_lev_score/2
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("holiday_valentines.hrl").
-include("var.hrl").
-include("gain.hrl").
-include("trigger.hrl").

%% 修复2020.2.14出现的部分0点开启活动时在线并且捐献过积分的玩家（2.7开服刚满足活动8天开服天数限制的服）重登之后数据异常问题
repair_data(all) ->
    role_group:apply(world, {holiday_valentines, repair_data, []});
repair_data(Role = #role{power = Power, id = RoleId, m_holiday_valentines = MH = #m_holiday_valentines{score = OldScore}}) ->
    case role_score(RoleId) of
        RoleScore when is_integer(RoleScore) andalso RoleScore > OldScore ->
            case holiday_lib:get_open_holiday(Role, [?hd_3049_func_valentines, ?hd_93049_func_valentines, ?hd_993049_func_valentines]) of
                #holiday{camp_id = 49905} ->
                    case var:get_var(Role, acc, ?var_holiday_valentines_repair_flag, ?false) of
                        ?false ->
                            OpenSrvTime = game_lib:server_open_time(ms),
                            MinTime = 1581004800,
                            MaxTime = 1581091200,
                            NRole = var:set_var(Role, acc, ?var_holiday_valentines_repair_flag, ?true),
                            case OpenSrvTime >= MinTime andalso OpenSrvTime < MaxTime of
                                true ->
                                    NewMH = MH#m_holiday_valentines{camp_id = 49905, score = RoleScore},
                                    NRole1 =NRole#role{m_holiday_valentines = NewMH},
                                    push_base_info(NRole1),
                                    rank_listener:handle(valentines_score, NRole1, #{time => date:unixtime(), count => RoleScore, power => Power}),
                                    ?INFO("玩家~w执行情人节活动数据修复,积分由~w修复为~w", [RoleId, OldScore, RoleScore]),
                                    {ok, NRole1};
                                _ ->
                                    {ok, NRole}
                            end;
                        _ ->
                            {ok, Role}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.


%% @doc 初始化
-spec init() -> #m_holiday_valentines{}.
init() -> #m_holiday_valentines{}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_holiday_valentines = MH = #m_holiday_valentines{camp_id = RoleCampId, reward = RewardList}}) ->
    {EndCampId, EndScore, EndMaxScore} =  sys_env:get(end_valentines_score, {0, 0, 0}),
    NewRole =
        case holiday_lib:get_open_holiday(Role, [?hd_3049_func_valentines, ?hd_93049_func_valentines, ?hd_993049_func_valentines]) of
            #holiday{camp_id = RoleCampId} ->
                Role;
            #holiday{camp_id = NewCampId} when EndCampId =:= RoleCampId andalso RoleCampId > 0 ->
                MailRole = mail_reward(Role, RewardList, EndScore, EndMaxScore),
                EndMH = MH#m_holiday_valentines{camp_id = NewCampId, reward = [], score = 0, ext = []},
                NRole1 = MailRole#role{m_holiday_valentines = EndMH},
                NRole1;
            #holiday{camp_id = NewCampId} ->
                NRole2 = Role#role{m_holiday_valentines = MH#m_holiday_valentines{camp_id = NewCampId, reward = [], score = 0, ext = []}},
                NRole2;
            _  when EndCampId =:= RoleCampId andalso RoleCampId > 0 ->
                MailRole = mail_reward(Role, RewardList, EndScore, EndMaxScore),
                EndMH = MH#m_holiday_valentines{camp_id = 0, reward = [], score = 0, ext = []},
                NRole3 = MailRole#role{m_holiday_valentines = EndMH},
                NRole3;
            _ ->
                NRole4 = Role#role{m_holiday_valentines = MH#m_holiday_valentines{camp_id = 0, reward = [], score = 0, ext = []}},
                NRole4
        end,
    holiday:push_bid_can_reward(NewRole, ?hd_93049_func_valentines),
    {ok, NewRole}.
%% @doc 登录
-spec login(#role{}) -> {ok, #role{}}.
login(OldRole) ->
    {_, Role = #role{m_holiday_valentines = MH = #m_holiday_valentines{camp_id = RoleCampId, reward = RewardList}}} = repair_data(OldRole),
    {EndCampId, EndScore, EndMaxScore} =  sys_env:get(end_valentines_score, {0, 0, 0}),
    NewRole =
    case holiday_lib:get_open_holiday(Role, [?hd_3049_func_valentines, ?hd_93049_func_valentines, ?hd_993049_func_valentines]) of
        #holiday{camp_id = RoleCampId} ->
            Role;
        #holiday{camp_id = NewCampId} when EndCampId =:= RoleCampId andalso RoleCampId > 0 ->
            MailRole = mail_reward(Role, RewardList, EndScore, EndMaxScore),
            EndMH = MH#m_holiday_valentines{camp_id = NewCampId, reward = [], score = 0, ext = []},
            NRole1 = MailRole#role{m_holiday_valentines = EndMH},
            NRole1;
        #holiday{camp_id = NewCampId} ->
            NRole2 = Role#role{m_holiday_valentines = MH#m_holiday_valentines{camp_id = NewCampId, reward = [], score = 0, ext = []}},
            NRole2;
        _  when EndCampId =:= RoleCampId andalso RoleCampId > 0 ->
            MailRole = mail_reward(Role, RewardList, EndScore, EndMaxScore),
            EndMH = MH#m_holiday_valentines{camp_id = 0, reward = [], score = 0, ext = []},
            NRole3 = MailRole#role{m_holiday_valentines = EndMH},
            NRole3;
        _ ->
            NRole4 = Role#role{m_holiday_valentines = MH#m_holiday_valentines{camp_id = 0, reward = [], score = 0, ext = []}},
            NRole4
    end,
    holiday:push_bid_can_reward(NewRole, ?hd_93049_func_valentines),
    {ok, NewRole}.

%% @doc 推送活动基础信息
-spec push_base_info(#role{}) -> ok.
push_base_info(Role = #role{pid = RolePid, m_holiday_valentines = #m_holiday_valentines{camp_id = CampId, reward = RewardList, score = MyScore}}) ->
    {SysTemCampId, Score, MaxScore} =  sys_env:get(valentines_score, {0, 0, 0}),
    Now = date:unixtime(),
    case holiday_lib:get_open_holiday(Role, [?hd_3049_func_valentines, ?hd_93049_func_valentines, ?hd_993049_func_valentines]) of
        #holiday{camp_id = CampId, end_time = EndTime} when SysTemCampId =:= CampId ->
            LastTime = max(0, EndTime - Now),
            {NowLev, NowScore, NowMaxScore} = get_lev_score(Score, MaxScore),
            role:apply(async, RolePid, {holiday_valentines, point, []}),
            holiday:push_bid_can_reward(Role, ?hd_93049_func_valentines),
            role:pack_send(28500, {LastTime, NowLev, NowScore, NowMaxScore, MyScore, Score, MaxScore, RewardList});
        _ ->
            role:pack_send(28500, {0, 0, 0, 0, 0, 0, 0, []})
    end,
    ok.

%% @doc 刷新红点
point(Role) ->
    NRole1 = var:set_var(Role, day, ?var_day_holiday_valentines_login, ?true),
    holiday:push_bid_can_reward(NRole1, ?hd_93049_func_valentines),
    {ok, NRole1}.

%% @doc 领取奖励
-spec get_reward(list(), #role{}) -> {ok, #role{}} | {false, string()}.
get_reward(IdList, Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3049_func_valentines, ?hd_93049_func_valentines, ?hd_993049_func_valentines]) of
        #holiday{} ->
            case check_reward_cond(IdList, Role, []) of
                {ok, DataRewardList} ->
                    Gain = format:val_to_gain(DataRewardList, holiday_merge_goal),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, GainRole = #role{m_holiday_valentines = MH = #m_holiday_valentines{reward = RewardList}}} ->
                            NewMH = MH#m_holiday_valentines{reward = IdList ++ RewardList},
                            NewRole = GainRole#role{m_holiday_valentines = NewMH},
                            push_base_info(NewRole),
                            log:log_gain(Gain, Role, NewRole, ?LS("甜蜜大作战积分奖励"), ?LS("领取奖励")),
                            {ok, NewRole};
                        _ ->
                            {false, ?T("领取奖励失败")}
                    end;
                {false, Reason} ->
                    {false, Reason};
                _ ->
                    {false, ?T("没有奖励")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 捐献物品
-spec donate(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, string()}.
donate(Role = #role{power = Power, m_holiday_valentines = #m_holiday_valentines{}, pid = RolePid}, Id, Num) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3049_func_valentines, ?hd_93049_func_valentines, ?hd_993049_func_valentines]) of
        #holiday{} ->
            Item1 = ?holiday_val_item1,
            Item2 = ?holiday_val_item2,
            ScoreNum = if
                           Id =:= Item1 ->
                               ?holiday_val_score1 * Num;
                           Id =:= Item2 ->
                               ?holiday_val_score2 * Num;
                           true ->
                               ?holiday_val_score3 * Num
                       end,
            Reward = [{?val_score_item_id, ScoreNum}],
            Expend = [{Id, Num}],
            Gain = format:val_to_gain(Reward, holiday_valentines_gain),
            Loss = format:val_to_loss(Expend, holiday_valentines_loss),
            case role_gain:do_notice(Role, Gain ++ Loss, #gain_loss_opts{type = ?gain_notice_text}) of
                {ok, GainRole = #role{m_holiday_valentines = MH = #m_holiday_valentines{score = OldScore}}} ->
                    log:log_gain(Gain, Role, GainRole, ?LS("甜蜜大作战捐献"), ?LS("甜蜜大作战捐献")),
                    holiday_valentines_mgr:info({add_score, RolePid, ScoreNum}),
                    NewScore = OldScore + ScoreNum,
                    NewMH = MH#m_holiday_valentines{score = NewScore},
                    NewRole = GainRole#role{m_holiday_valentines = NewMH},
                    NewRole1 = role_trigger:fire([#evt_donate_sweet_score{count = ScoreNum}], NewRole),
                    Now = date:unixtime(),
                    rank_listener:handle(valentines_score, NewRole1, #{time => Now, count => NewScore, power => Power}),
                    {ok, NewRole1};
                _ ->
                    {false, ?T("道具不足")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%%领取奖励时条件检查
check_reward_cond([], _, OldDataRewardList) ->
    {ok, OldDataRewardList};
check_reward_cond([Id | Rest], Role, OldDataRewardList) ->
    case check_reward_cond(Id, Role) of
        {ok, DataRewardList} ->
            check_reward_cond(Rest, Role, DataRewardList ++ OldDataRewardList);
        {false, Reason} ->
            {false, Reason}
    end;
check_reward_cond(_, _, _) ->
    {false, ?T("参数错误")}.
check_reward_cond(Id, #role{m_holiday_valentines = #m_holiday_valentines{camp_id = CampId, reward = RewardList}}) ->
    {SysTemCampId, Score, MaxScore} =  sys_env:get(valentines_score, {0, 0, 0}),
    case SysTemCampId =:= CampId andalso SysTemCampId > 0 of
        true ->
            Percent = Score / max(1, MaxScore) * 1000,
            case lists:member(Id, RewardList) of
                true ->
                    {false, ?T("你已经领取过该奖励了")};
                _ ->
                    case holiday_valentines_data:get_score_award(Id) of
                        {DataPercent, DataRewardList} when Percent >= DataPercent ->
                            {ok, DataRewardList};
                        _ ->
                            {false, ?T("当前不能领取该奖励")}
                    end
            end;
        _ ->
            {false, ?T("当前没有奖励可领取")}
    end.

%% @doc 得到等级积分
-spec get_lev_score(pos_integer(), pos_integer()) -> {pos_integer(), pos_integer(), pos_integer()}.
get_lev_score(Score, MaxScore) ->
    ALLIntervalDataList = holiday_valentines_data:get_all_lev(),
    ALLIntervalDataList1 = lists:keysort(1, ALLIntervalDataList),
    do_get_lev_score(Score, MaxScore, ALLIntervalDataList1, 0).

%%得到等级积分
do_get_lev_score(Score, MaxScore, IntervalList, OldAllPro) ->
    case IntervalList of
        [{Lev, Pro} | Rest] ->
            LevMaxScore = MaxScore * Pro / 1000,
            case Score > LevMaxScore of
                true ->
                    case Rest of
                        [] ->
                            {Lev, round(max(0, Score - MaxScore * OldAllPro / 1000)), round(MaxScore * max(0, (Pro - OldAllPro)) / 1000)};
                        _ ->
                            do_get_lev_score(Score, MaxScore, Rest, Pro)
                    end;
                _ ->
                    {Lev, round(max(0, Score - MaxScore * OldAllPro / 1000)), round(MaxScore * max(0, (Pro - OldAllPro)) / 1000)}
            end;
        _ ->
            {7, round(max(0, Score - MaxScore * 860 / 1000)), round(MaxScore * 140 / 1000)}
    end.

%% 邮件补发
mail_reward(Role, IdList, EndScore, EndMaxScore) ->
    ALLIntervalDataList = holiday_valentines_data:get_all_lev(),
    Pro = EndScore / EndMaxScore * 1000,
    case get_mail_reward(ALLIntervalDataList, Pro, IdList, []) of
        [] ->
            Role;
        RewardList when is_list(RewardList) ->
            {Assets, Items} = format:split_assets_items(RewardList),
            {ok, MailRole} = mail:add(Role, {?T("甜蜜大作战活动补发奖励"), ?T("亲爱的冒险者大人，这是您在甜蜜大作战活动中尚未领取的奖励，现通过邮件补发，请注意查收"), Assets, Items, ?LS("甜蜜大作战活动补发奖励"), ?day_s + date:unixtime()}),
            MailRole;
        _ ->
            Role
    end.

%%得到邮件奖励列表
get_mail_reward([], _, _, RewardList) ->
    RewardList;
get_mail_reward([{Lev, DataPro} | Rest], Pro, IdList, RewardList) ->
    case Pro >= DataPro of
        true ->
            case lists:member(Lev, IdList) of
                true ->
                    get_mail_reward(Rest, Pro, IdList, RewardList);
                _ ->
                    case holiday_valentines_data:get_score_award(Lev) of
                        {_, DataRewardList} ->
                            get_mail_reward(Rest, Pro, IdList, DataRewardList ++ RewardList);
                        _ ->
                            get_mail_reward(Rest, Pro, IdList, RewardList)
                    end
            end;
        _ ->
            get_mail_reward(Rest, Pro, IdList, RewardList)
    end;
get_mail_reward(_, _, _, RewardList) ->
    RewardList.



role_score({1009,<<"symix2_1358">>}) ->34;
role_score({1015,<<"symix2_1362">>}) ->35;
role_score({1021,<<"symix2_1361">>}) ->25;
role_score({1024,<<"symix2_1358">>}) ->34;
role_score({1028,<<"symix2_1357">>}) ->7;
role_score({103,<<"symix2_1362">>}) ->32;
role_score({104,<<"9377_1395">>}) ->45;
role_score({1044,<<"9377_1394">>}) ->22;
role_score({1044,<<"symix2_1361">>}) ->50;
role_score({1060,<<"symix_1362">>}) ->25;
role_score({1081,<<"9377_1395">>}) ->15;
role_score({109,<<"symix_1359">>}) ->16;
role_score({1091,<<"symix2_1359">>}) ->20;
role_score({1096,<<"symix_1361">>}) ->15;
role_score({1099,<<"symix_1358">>}) ->31;
role_score({1101,<<"symix_1358">>}) ->21;
role_score({1113,<<"symlf_3011">>}) ->48;
role_score({1121,<<"symlf_3007">>}) ->35;
role_score({1127,<<"symlf_3007">>}) ->21;
role_score({1134,<<"symix_1358">>}) ->21;
role_score({1135,<<"symix_1361">>}) ->14;
role_score({1135,<<"symlf_3007">>}) ->14;
role_score({1137,<<"symix_1361">>}) ->76;
role_score({1143,<<"symix_1362">>}) ->95;
role_score({1159,<<"symlf_3007">>}) ->137;
role_score({1171,<<"symix_1359">>}) ->36;
role_score({1171,<<"symix_1362">>}) ->30;
role_score({1176,<<"symlf_3007">>}) ->8;
role_score({120,<<"symix_1358">>}) ->14;
role_score({1200,<<"symix_1361">>}) ->15;
role_score({1243,<<"symix2_1361">>}) ->7;
role_score({125,<<"symlf_3007">>}) ->10;
role_score({1251,<<"symlf_3011">>}) ->51;
role_score({1303,<<"9377_1394">>}) ->28;
role_score({1309,<<"symlf_3008">>}) ->405;
role_score({1310,<<"symix2_1357">>}) ->21;
role_score({1310,<<"symix2_1361">>}) ->14;
role_score({1320,<<"symix2_1358">>}) ->35;
role_score({1332,<<"symlf_3007">>}) ->8;
role_score({1343,<<"symix2_1360">>}) ->15;
role_score({1346,<<"symlf_3011">>}) ->527;
role_score({1351,<<"symlf_3007">>}) ->19;
role_score({1354,<<"symix_1358">>}) ->12;
role_score({1367,<<"symix_1362">>}) ->9;
role_score({1383,<<"symix2_1361">>}) ->51;
role_score({139,<<"symix_1361">>}) ->22;
role_score({1399,<<"symix2_1357">>}) ->6;
role_score({140,<<"symix_1358">>}) ->15;
role_score({140,<<"symlf_3007">>}) ->190;
role_score({1412,<<"symix_1361">>}) ->56;
role_score({1419,<<"symlf_3011">>}) ->35;
role_score({1431,<<"symix2_1358">>}) ->14;
role_score({1469,<<"symlf_3008">>}) ->55;
role_score({1470,<<"symlf_3009">>}) ->11;
role_score({1476,<<"9377_1395">>}) ->14;
role_score({15,<<"symix2_1361">>}) ->25;
role_score({1505,<<"9377_1394">>}) ->400;
role_score({1515,<<"symix2_1358">>}) ->17;
role_score({152,<<"symix_1362">>}) ->50;
role_score({1528,<<"symix_1362">>}) ->28;
role_score({153,<<"symix_1362">>}) ->6;
role_score({1547,<<"symix2_1362">>}) ->19;
role_score({1552,<<"symix_1361">>}) ->13;
role_score({1588,<<"symlf_3007">>}) ->3;
role_score({1590,<<"symlf_3007">>}) ->95;
role_score({1601,<<"symix_1358">>}) ->20;
role_score({1606,<<"symix_1358">>}) ->47;
role_score({1623,<<"symix2_1358">>}) ->11;
role_score({1626,<<"symlf_3007">>}) ->156;
role_score({1630,<<"9377_1394">>}) ->27;
role_score({1662,<<"symlf_3008">>}) ->14;
role_score({1669,<<"symix2_1358">>}) ->52;
role_score({1670,<<"symix_1362">>}) ->83;
role_score({1697,<<"9377_1395">>}) ->35;
role_score({1716,<<"symix2_1362">>}) ->86;
role_score({1719,<<"symix2_1362">>}) ->8;
role_score({1730,<<"symlf_3009">>}) ->17;
role_score({1741,<<"symlf_3009">>}) ->34;
role_score({1746,<<"symix2_1362">>}) ->15;
role_score({1751,<<"symix_1362">>}) ->9;
role_score({1752,<<"symix2_1362">>}) ->84;
role_score({1774,<<"symix_1361">>}) ->44;
role_score({178,<<"icebird_811">>}) ->80;
role_score({1804,<<"symix_1362">>}) ->28;
role_score({1806,<<"9377_1395">>}) ->460;
role_score({184,<<"symix2_1357">>}) ->16;
role_score({1851,<<"symix2_1361">>}) ->14;
role_score({1857,<<"symlf_3009">>}) ->14;
role_score({186,<<"symix_1361">>}) ->27;
role_score({1865,<<"symix_1361">>}) ->45;
role_score({1865,<<"symix2_1358">>}) ->20;
role_score({1870,<<"symlf_3008">>}) ->8;
role_score({1890,<<"symix_1361">>}) ->13;
role_score({1919,<<"symlf_3009">>}) ->19;
role_score({1932,<<"symix_1362">>}) ->81;
role_score({1966,<<"9377_1395">>}) ->15;
role_score({1970,<<"9377_1395">>}) ->8;
role_score({1980,<<"symix_1361">>}) ->34;
role_score({199,<<"symix2_1358">>}) ->175;
role_score({1991,<<"symix2_1358">>}) ->1;
role_score({2000,<<"9377_1395">>}) ->19;
role_score({2002,<<"9377_1395">>}) ->10;
role_score({2005,<<"symlf_3008">>}) ->14;
role_score({2016,<<"9377_1395">>}) ->44;
role_score({2063,<<"symix_1362">>}) ->16;
role_score({208,<<"9377_1395">>}) ->19;
role_score({208,<<"symix2_1362">>}) ->58;
role_score({2081,<<"symix2_1360">>}) ->31;
role_score({2086,<<"symix_1361">>}) ->35;
role_score({209,<<"9377_1394">>}) ->16;
role_score({2110,<<"symlf_3011">>}) ->6;
role_score({2112,<<"symix2_1362">>}) ->41;
role_score({2116,<<"symix_1362">>}) ->73;
role_score({2141,<<"symix_1359">>}) ->26;
role_score({2145,<<"symix_1362">>}) ->14;
role_score({2190,<<"symlf_3011">>}) ->36;
role_score({2199,<<"9377_1394">>}) ->37;
role_score({2226,<<"symix2_1361">>}) ->67;
role_score({2241,<<"symix_1362">>}) ->16;
role_score({225,<<"symix2_1357">>}) ->6;
role_score({2253,<<"symix_1361">>}) ->16;
role_score({2268,<<"symix2_1358">>}) ->71;
role_score({2270,<<"symix2_1357">>}) ->6;
role_score({2299,<<"symlf_3008">>}) ->17;
role_score({23,<<"symix2_1358">>}) ->12;
role_score({2318,<<"symix_1361">>}) ->31;
role_score({2319,<<"symlf_3009">>}) ->16;
role_score({2321,<<"9377_1395">>}) ->8;
role_score({2331,<<"symix2_1359">>}) ->16;
role_score({2334,<<"symix_1362">>}) ->59;
role_score({234,<<"symix2_1362">>}) ->16;
role_score({2357,<<"symix_1362">>}) ->59;
role_score({2360,<<"symlf_3011">>}) ->13;
role_score({2365,<<"9377_1395">>}) ->14;
role_score({2376,<<"symix2_1360">>}) ->61;
role_score({2386,<<"symlf_3011">>}) ->115;
role_score({2397,<<"symix_1361">>}) ->70;
role_score({240,<<"symix2_1361">>}) ->30;
role_score({2414,<<"symlf_3011">>}) ->12;
role_score({2500,<<"symlf_3011">>}) ->16;
role_score({2507,<<"symlf_3011">>}) ->54;
role_score({2509,<<"symix2_1362">>}) ->7;
role_score({2517,<<"symix2_1360">>}) ->16;
role_score({2538,<<"symlf_3011">>}) ->5;
role_score({2550,<<"symlf_3008">>}) ->15;
role_score({256,<<"symix_1362">>}) ->86;
role_score({2563,<<"symlf_3009">>}) ->28;
role_score({2572,<<"symlf_3009">>}) ->29;
role_score({2612,<<"symix_1359">>}) ->21;
role_score({2631,<<"symlf_3011">>}) ->6;
role_score({2648,<<"symix_1359">>}) ->15;
role_score({2660,<<"9377_1394">>}) ->8;
role_score({2663,<<"symix2_1362">>}) ->14;
role_score({2664,<<"symlf_3007">>}) ->1;
role_score({268,<<"symix2_1360">>}) ->16;
role_score({2695,<<"9377_1394">>}) ->34;
role_score({27,<<"symix_1359">>}) ->19;
role_score({2700,<<"symix_1359">>}) ->17;
role_score({2707,<<"symix_1361">>}) ->15;
role_score({2711,<<"symix2_1362">>}) ->20;
role_score({2726,<<"9377_1395">>}) ->24;
role_score({273,<<"symix2_1357">>}) ->8;
role_score({2734,<<"symix2_1362">>}) ->41;
role_score({2740,<<"9377_1394">>}) ->8;
role_score({2750,<<"9377_1394">>}) ->37;
role_score({2761,<<"symix2_1360">>}) ->25;
role_score({2787,<<"symix2_1358">>}) ->14;
role_score({2790,<<"symix2_1358">>}) ->11;
role_score({2791,<<"symix2_1359">>}) ->134;
role_score({283,<<"symlf_3007">>}) ->48;
role_score({2858,<<"symix2_1359">>}) ->18;
role_score({2860,<<"symix2_1358">>}) ->31;
role_score({2865,<<"symix2_1361">>}) ->26;
role_score({2878,<<"symix_1361">>}) ->30;
role_score({2885,<<"symix2_1358">>}) ->28;
role_score({2887,<<"symix_1361">>}) ->35;
role_score({29,<<"9377_1395">>}) ->15;
role_score({291,<<"symlf_3011">>}) ->19;
role_score({2939,<<"symlf_3011">>}) ->22;
role_score({2958,<<"symix2_1361">>}) ->30;
role_score({3008,<<"9377_1394">>}) ->41;
role_score({3018,<<"9377_1395">>}) ->41;
role_score({3025,<<"symix_1359">>}) ->22;
role_score({3048,<<"symlf_3007">>}) ->186;
role_score({3059,<<"symix2_1358">>}) ->7;
role_score({3064,<<"9377_1394">>}) ->142;
role_score({3073,<<"9377_1395">>}) ->12;
role_score({3092,<<"symix2_1359">>}) ->325;
role_score({31,<<"symix_1362">>}) ->49;
role_score({3134,<<"symlf_3008">>}) ->7;
role_score({3141,<<"symix2_1359">>}) ->39;
role_score({3142,<<"9377_1395">>}) ->15;
role_score({3199,<<"9377_1395">>}) ->76;
role_score({3217,<<"symix2_1360">>}) ->119;
role_score({3222,<<"symlf_3007">>}) ->12;
role_score({325,<<"symix2_1357">>}) ->16;
role_score({3297,<<"symlf_3009">>}) ->49;
role_score({333,<<"9377_1395">>}) ->15;
role_score({3348,<<"symlf_3007">>}) ->43;
role_score({3401,<<"9377_1394">>}) ->14;
role_score({3409,<<"9377_1394">>}) ->6;
role_score({3413,<<"9377_1394">>}) ->17;
role_score({344,<<"9377_1395">>}) ->231;
role_score({346,<<"symix2_1362">>}) ->7;
role_score({35,<<"symlf_3011">>}) ->27;
role_score({3517,<<"symlf_3008">>}) ->255;
role_score({353,<<"9377_1394">>}) ->43;
role_score({353,<<"symix_1358">>}) ->21;
role_score({3593,<<"symlf_3009">>}) ->20;
role_score({3601,<<"symlf_3007">>}) ->388;
role_score({362,<<"icebird_811">>}) ->15;
role_score({3622,<<"symlf_3009">>}) ->15;
role_score({3623,<<"symlf_3011">>}) ->16;
role_score({3639,<<"symlf_3008">>}) ->15;
role_score({364,<<"symix2_1359">>}) ->56;
role_score({3698,<<"symlf_3011">>}) ->16;
role_score({3715,<<"symlf_3008">>}) ->19;
role_score({3743,<<"symlf_3008">>}) ->9;
role_score({3748,<<"symlf_3008">>}) ->66;
role_score({3749,<<"symlf_3011">>}) ->24;
role_score({375,<<"symix2_1359">>}) ->14;
role_score({3751,<<"9377_1394">>}) ->65;
role_score({3794,<<"symlf_3008">>}) ->119;
role_score({381,<<"symix_1359">>}) ->15;
role_score({3859,<<"symlf_3007">>}) ->7;
role_score({389,<<"symix2_1360">>}) ->24;
role_score({39,<<"symix2_1358">>}) ->51;
role_score({3965,<<"symlf_3007">>}) ->41;
role_score({397,<<"symlf_3007">>}) ->144;
role_score({4025,<<"symlf_3007">>}) ->35;
role_score({409,<<"symix2_1357">>}) ->23;
role_score({4092,<<"symlf_3008">>}) ->16;
role_score({4132,<<"9377_1394">>}) ->50;
role_score({4156,<<"9377_1394">>}) ->13;
role_score({4246,<<"symlf_3009">>}) ->19;
role_score({4309,<<"9377_1394">>}) ->90;
role_score({431,<<"9377_1395">>}) ->12;
role_score({440,<<"9377_1395">>}) ->23;
role_score({45,<<"symix2_1360">>}) ->19;
role_score({4562,<<"symlf_3009">>}) ->14;
role_score({4574,<<"symlf_3008">>}) ->20;
role_score({46,<<"symix_1361">>}) ->20;
role_score({466,<<"icebird_811">>}) ->11;
role_score({505,<<"symlf_3007">>}) ->26;
role_score({512,<<"symix2_1357">>}) ->17;
role_score({52,<<"9377_1394">>}) ->11;
role_score({52,<<"symix2_1359">>}) ->74;
role_score({536,<<"9377_1394">>}) ->15;
role_score({539,<<"symix_1359">>}) ->20;
role_score({548,<<"symix2_1357">>}) ->19;
role_score({563,<<"symlf_3009">>}) ->20;
role_score({579,<<"symix_1362">>}) ->56;
role_score({587,<<"symix_1361">>}) ->15;
role_score({614,<<"symlf_3008">>}) ->33;
role_score({616,<<"9377_1395">>}) ->73;
role_score({63,<<"symix_1361">>}) ->34;
role_score({644,<<"symix_1359">>}) ->14;
role_score({662,<<"9377_1394">>}) ->16;
role_score({681,<<"9377_1395">>}) ->8;
role_score({689,<<"symix_1359">>}) ->22;
role_score({692,<<"symlf_3011">>}) ->14;
role_score({693,<<"symix_1358">>}) ->79;
role_score({71,<<"symix_1359">>}) ->115;
role_score({71,<<"symlf_3008">>}) ->15;
role_score({710,<<"symix2_1362">>}) ->25;
role_score({723,<<"symix2_1357">>}) ->15;
role_score({744,<<"symix2_1357">>}) ->55;
role_score({749,<<"9377_1394">>}) ->20;
role_score({750,<<"symix2_1361">>}) ->110;
role_score({758,<<"symix2_1361">>}) ->41;
role_score({758,<<"symix2_1362">>}) ->226;
role_score({77,<<"symlf_3007">>}) ->15;
role_score({782,<<"symlf_3008">>}) ->154;
role_score({828,<<"symix_1359">>}) ->15;
role_score({828,<<"symix_1362">>}) ->13;
role_score({839,<<"symlf_3011">>}) ->20;
role_score({851,<<"symix2_1358">>}) ->66;
role_score({865,<<"symix_1362">>}) ->8;
role_score({87,<<"symix2_1360">>}) ->54;
role_score({88,<<"symix2_1359">>}) ->5;
role_score({923,<<"symix2_1361">>}) ->34;
role_score({939,<<"symix2_1357">>}) ->146;
role_score({940,<<"symix2_1357">>}) ->6;
role_score({968,<<"symix2_1358">>}) ->42;
role_score({982,<<"9377_1394">>}) ->90;
role_score(_) -> 0.








