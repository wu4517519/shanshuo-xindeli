%%----------------------------------------------------
% 转盘
%% @author liufenglin
%%----------------------------------------------------
-module(holiday_dial2).
-export([
    login/1
    ,zero_flush/1
    ,init/0
    ,info/1
    ,do_dial/3
    ,do_push/1
    ,get_award/2
    ,do_notice/2
    ,get_log/2
    ,buy/2
    ,gm_ref/1
]).
-include("common.hrl").
-include("role.hrl").
-include("dial.hrl").
-include("combat.hrl").
-include("partner.hrl").
-include("unit.hrl").
-include("assets.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("var.hrl").
-include("trigger.hrl").
-include("activity.hrl").
-include("holiday.hrl").


%% @doc GM命令 清除所有次数
gm_ref(Role = #role{lev = Lev}) ->
    NewAwardList = [{Id, 0}||{LevMin, LevMax, Id}<-holiday_dial_data:get_award_ids(), Lev >= LevMin andalso Lev =< LevMax],
    NewMDial = #m_holiday_dial{lev = Lev, award_list = NewAwardList},
    Role1 = Role#role{m_holiday_dial = NewMDial},
    var:set_var(Role1, acc, ?var_dial_count, []).

%% 初始化
init() ->
    #m_holiday_dial{}.


do_ref(AwardList, Lev, Num) ->
    Fun = fun({LevMin, LevMax, Id}, Acc) ->
        case Lev >= LevMin andalso Lev =< LevMax of
            true ->
                NeedNum = holiday_dial_data:get_award_need_num(Id),
                case list_util:keyfind(Id, AwardList, 0) of
                    0 when Num >= NeedNum ->
                        [{Id, 1} | Acc];
                    Status ->
                        [{Id, Status} | Acc]
                end
        end
    end,
    lists:foldl(Fun, [], holiday_dial_data:get_award_ids()).

%% @doc 角色登录处理
-spec login(#role{}) -> ok | {ok, #role{}}.
login(Role = #role{lev = LevT, m_holiday_dial = MDial = #m_holiday_dial{lev = OpenLev, camp_id = CampId, num = Num, award_list = AwardList, old_data = OldData}}) ->
    Lev = max(10, LevT),
    case holiday_lib:get_open_holiday(?holiday_dail) of
        #holiday{camp_id = CampId} ->
            NewAwardList = do_ref(AwardList, OpenLev, Num),
            holiday:push_bid_can_reward(Role, ?holiday_dail),
            Role#role{m_holiday_dial = MDial#m_holiday_dial{award_list = NewAwardList}};
        #holiday{camp_id = NewCampId} when AwardList =/= []->
            NewAwardList = [{Id, 0}||{LevMin, LevMax, Id}<-holiday_dial_data:get_award_ids(), Lev >= LevMin andalso Lev =< LevMax],
            NewMDial = #m_holiday_dial{camp_id = NewCampId, lev = Lev, award_list = NewAwardList, old_data = [MDial]},
            NRole = Role#role{m_holiday_dial = NewMDial},
            NewRole = var:set_var(NRole, acc, ?var_dial_count, []),
            holiday:push_bid_can_reward(NewRole, ?holiday_dail),
            NewRole;
        #holiday{camp_id = NewCampId} ->
            NewAwardList = [{Id, 0}||{LevMin, LevMax, Id}<-holiday_dial_data:get_award_ids(), Lev >= LevMin andalso Lev =< LevMax],
            NewMDial = #m_holiday_dial{camp_id = NewCampId, lev = Lev, award_list = NewAwardList, old_data = OldData},
            NRole = Role#role{m_holiday_dial = NewMDial},
            NewRole = var:set_var(NRole, acc, ?var_dial_count, []),
            holiday:push_bid_can_reward(NewRole, ?holiday_dail),
            NewRole;
        _ when AwardList =/= []->
            NewMDial = #m_holiday_dial{old_data = [MDial]},
            NRole = Role#role{m_holiday_dial = NewMDial},
            var:set_var(NRole, acc, ?var_dial_count, []);
        _ ->
            Role
    end.

%% @doc 角色登录处理
-spec zero_flush(#role{}) -> ok | {ok, #role{}}.
zero_flush(Role = #role{lev = Lev, m_holiday_dial = MDial = #m_holiday_dial{camp_id = CampId, lev = OpenLev, num = Num, award_list = AwardList, old_data = OldData}}) ->
    Role2 =
    case holiday_lib:get_open_holiday(?holiday_dail) of
        #holiday{camp_id = CampId} ->
            NewAwardList = do_ref(AwardList, OpenLev, Num),
            holiday:push_bid_can_reward(Role, ?holiday_dail),
            Role#role{m_holiday_dial = MDial#m_holiday_dial{award_list = NewAwardList}};
        #holiday{camp_id = NewCampId} when AwardList =/= []->
            NewAwardList = [{Id, 0}||{LevMin, LevMax, Id}<-holiday_dial_data:get_award_ids(), Lev >= LevMin andalso Lev =< LevMax],
            NewMDial = #m_holiday_dial{camp_id = NewCampId, lev = Lev, award_list = NewAwardList, old_data = [MDial]},
            NRole = Role#role{m_holiday_dial = NewMDial},
            NewRole = var:set_var(NRole, acc, ?var_dial_count, []),
            holiday:push_bid_can_reward(NewRole, ?holiday_dail),
            NewRole;
        #holiday{camp_id = NewCampId} ->
            NewAwardList = [{Id, 0}||{LevMin, LevMax, Id}<-holiday_dial_data:get_award_ids(), Lev >= LevMin andalso Lev =< LevMax],
            NewMDial = #m_holiday_dial{camp_id = NewCampId, lev = Lev, award_list = NewAwardList, old_data = OldData},
            NRole = Role#role{m_holiday_dial = NewMDial},
            NewRole = var:set_var(NRole, acc, ?var_dial_count, []),
            holiday:push_bid_can_reward(NewRole, ?holiday_dail),
            NewRole;
        _ when AwardList =/= []->
            NewMDial = #m_holiday_dial{old_data = [MDial]},
            NRole = Role#role{m_holiday_dial = NewMDial},
            holiday:push_bid_can_reward(NRole, ?holiday_dail),
            var:set_var(NRole, acc, ?var_dial_count, []);
        _ ->
            holiday:push_bid_can_reward(Role, ?holiday_dail),
            Role
    end,
    {ok, Role2}.

%% @doc 请求转盘活动信息
info(Role = #role{m_holiday_dial = #m_holiday_dial{num = Num, lev = Lev, award_list = AwardList}}) ->
    AllGold = holiday_dial_mgr:get_award(?holiday_dail),
    Flag = var:get_var(Role, day, ?var_day_dial_free, ?false),
    sys_conn:pack_send(16670, {Num, AllGold, Flag, Lev, AwardList}).

%% @doc 处理转盘展示
do_push(_Role) ->
    {Count, Awards} =
    case erase(dial_award_list) of
        undefined -> {0, []};
        {CountT, List} -> {CountT, List}
    end,
    sys_conn:pack_send(16672, {Count, Awards}).

%% @doc 获取日志数据
get_log(_Role, 2) ->
    holiday_dial_mgr:get_log();
get_log(#role{m_holiday_dial = #m_holiday_dial{logs = List}}, _) ->
    List.

%% @doc 转盘活动购买道具
buy(Role, Num) ->
    ItemId = holiday_dial_data:get_constant(lottery_ticket),
    Expend = holiday_dial_data:get_constant(item_price) * Num,
    Loss = format:val_to_loss([{?assets_gold, Expend}], holiday_dial2_buy),
    Gain = format:val_to_gain([{ItemId, Num}], holiday_dial2_buy),
    case role_gain:do_notice(Role, Gain ++ Loss) of
        {ok, NewRole} ->
            log:log_gain(Loss ++ Gain, Role, NewRole, ?log_dial, util:fbin("转盘活动购买道具:~w", [Num])),
            {ok, NewRole};
        {false, #loss{msg = Msg}} ->
            {false, Msg};
        {false, #gain{msg = Msg}} ->
            {false, Msg}
    end.

%% @doc 领取积分宝箱
get_award(Role = #role{m_holiday_dial = MDial =#m_holiday_dial{lev = Lev, award_list = MyAwardList}}, AwardId) ->
    case lists:keyfind(AwardId, 1, MyAwardList) of
        {AwardId, 1} ->
            AwardList = holiday_dial_data:get_award({AwardId, Lev}),
            GL = format:val_to_gain(AwardList, make_dial),
            case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_show}) of
                {false, Msg} ->
                    {false, Msg};
                {ok, Role1} ->
                    log:log_gain(GL, Role, Role1, ?log_dial, util:fbin("领取积分宝箱:~w", [AwardId])),
                    NewAwardList = lists:keyreplace(AwardId, 1, MyAwardList, {AwardId,2}),
                    NewMDial = MDial#m_holiday_dial{award_list = NewAwardList},
                    NewRole = Role1#role{m_holiday_dial = NewMDial},
                    holiday:push_bid_can_reward(NewRole, ?holiday_dail),
                    info(NewRole),
                    {ok, NewRole}
            end;
        {AwardId, 2} ->
            {false, ?T("奖励已领取")};
        _ ->
            {false, ?T("奖励不可领取")}
    end.

%% @doc 请求抽奖
do_dial(Role = #role{m_holiday_dial = MDial =#m_holiday_dial{lev = OpenLev, count = TotulCount, list = DialList}}, Count, IsPass) when Count==10 orelse Count==1 ->
    case holiday_lib:get_open_holiday(?holiday_dail) of
        #holiday{} ->
            ItemId = holiday_dial_data:get_constant(lottery_ticket),
            Expend = case Count of
                         1 -> holiday_dial_data:get_constant(cost_once);
                         10 -> holiday_dial_data:get_constant(cost_ten)
                     end,
            RandList = [Rf||Rf = #holiday_dial_rand_data{limit_lev_min = MinLev, limit_lev_max = MaxLev}<- holiday_dial_data:get_rank(), OpenLev >= MinLev andalso OpenLev =< MaxLev],
            Flag = var:get_var(Role, day, ?var_day_dial_free, ?false),
            case Flag == ?false andalso Count == 1 of
                true ->
                    Role1 = var:set_var(Role, day, ?var_day_dial_free, ?true),
                    do_dial(DialList, TotulCount, RandList, Count, MDial, Role1, IsPass);
                _ ->
                    case role_gain:do(Role, [#loss{label = item_base_id, val = [{ItemId, Count}]}]) of
                        {ok, Role1} ->
                            log:log_gain([#loss{label = item_base_id, val = [{ItemId, Count}]}], Role, Role1, ?log_dial,
                                util:fbin("用券转盘~w次 ", [Count])),
                            do_dial(DialList, TotulCount, RandList, Count, MDial, Role1, IsPass);
                        _ ->
                            Gl = format:val_to_loss([{gold, Expend}], dial),
                            case role_gain:do(Role, Gl) of
                                {ok, Role1} ->
                                    log:log_gain(Gl, Role, Role1, ?log_dial, util:fbin("钻石转盘~w次 ", [Count])),
                                    do_dial(DialList, TotulCount, RandList, Count, MDial, Role1, IsPass);
                                _ ->
                                    {false, ?T("钻石不足")}
                            end
                    end
            end;
        _ ->
            {false, ?T("活动未开启")}
    end;
do_dial(_Role, _, _) ->
    {false, ?T("参数错误")}.

%% 转盘处理
do_dial(DialList, TotulCount, RandList, Count, MDial = #m_holiday_dial{logs = Logs}, Role1 = #role{name = Name}, IsPass) ->
    LimitList = var:get_var(Role1, acc, ?var_dial_count, []),
    {Num, AwardList, NewTotulCount, NewDialList, NewLimitList} = do_dial2(Count, RandList, 0, [], TotulCount, DialList, LimitList),
    NewAwardList = do_award_list(MDial#m_holiday_dial.award_list, NewTotulCount),

    {AwardList2, NoticeList} = get_award_list(AwardList, Role1#role.id),
    AddLogs = [{Name, Bid, NumT} || {_, Bid, NumT} <- NoticeList],

    NewLogs = lists:sublist(AddLogs ++ Logs, ?holiday_dial_max_log),

    NewMDial = MDial#m_holiday_dial{count = NewTotulCount, num = NewTotulCount, logs = NewLogs, list = NewDialList, award_list = NewAwardList},
    Role2 = var:set_var(Role1, acc, ?var_dial_count, NewLimitList),
    NewRole = Role2#role{m_holiday_dial = NewMDial},
    AddGold = (NewTotulCount-TotulCount) * holiday_dial_data:get_constant(bouns_add),


    GL = format:val_to_gain(item_lib:merge(AwardList2, []), make_dial),
    case role_gain:do(NewRole, GL) of
        {false, Msg} ->
            {false, Msg};
        {ok, NewRole2} ->
            holiday_dial_mgr:info({add, AddGold}),
            erase(dial_award_list),
            put(dial_award_list, {Count, AwardList2}),
            case IsPass of
                ?true ->
                    role:redirect(NewRole2, 16672, {});
                _ -> ok
            end,
            case AddLogs of
                [_|_] ->
                    erlang:send_after(5000, holiday_dial_mgr, {add_log, AddLogs});
%%            info({add_log, Type, AddLogs});
                _ ->
                    ok
            end,
            do_notice(NewRole#role.id, NewRole#role.name, NoticeList),
            log:log_gain(GL, NewRole, NewRole2, ?log_dial, util:fbin("起始第~w次转盘  总共~w次, 奖励:~w ", [TotulCount, (NewTotulCount-TotulCount), AwardList2])),
            info(NewRole2),
            holiday:push_bid_can_reward(NewRole2, ?holiday_dail),
            {ok, NewRole2, Num}
    end.

%% 传闻处理
do_notice(_Rid, _Name, []) ->
    skip;
do_notice({Rid, SrvId}, Name, [{_NoticeRank, ItemId, ItemNum}|List]) ->
    Msg1 = util:format_ex(?T("好运连连！恭喜~s在星辰宝箱活动中抽到~s奖励！普天同庆"), [color:format({name, {Rid, SrvId}, Name}), color:format({item, {ItemId, ItemNum}})]),
%%    Msg2 = util:format_ex(?T("等丰厚奖励, ~s"), [color:format({click,{?click_type_dial,?color_green,[],?T("【快去参与吧】")}})]),
%%    Fun = fun({NoticeRank, ItemId, ItemNum}, Acc) ->
%%                  if
%%                      NoticeRank == 1 ->
%%                          MsgTemp = util:format_ex(?T("特等奖：~s"), [color:format({item, {ItemId, ItemNum}})]),
%%                          [{1, MsgTemp}|Acc];
%%                      NoticeRank == 2 ->
%%                          MsgTemp = util:format_ex(?T(", 一等奖：~s"), [color:format({item, {ItemId, ItemNum}})]),
%%                          [{2, MsgTemp}|Acc];
%%                      NoticeRank == 3 ->
%%                          MsgTemp = util:format_ex(?T(", 二等奖：~s"), [color:format({item, {ItemId, ItemNum}})]),
%%                          [{3, MsgTemp}|Acc];
%%                      erlang:length(Acc) <3 ->
%%                          MsgTemp = util:format_ex(?T(", ~s"), [color:format({item, {ItemId, ItemNum}})]),
%%                          [{4, MsgTemp}|Acc];
%%                      true ->
%%                          Acc
%%                  end
%%          end,
%%    NewMsg = lists:keysort(1, lists:foldl(Fun, [], lists:reverse(lists:keysort(1, List)))),
%%    NewMsg2 = case erlang:length(NewMsg)>3 of
%%                  true ->
%%                      {MsgTemp, _} = lists:split(3, NewMsg),
%%                      MsgTemp;
%%                  _ ->
%%                      NewMsg
%%              end,
%%    Fun2 = fun({_, MsgTemp}, Acc) ->
%%                   <<Acc/binary, MsgTemp/binary>>
%%           end,
%%    NoticeMsg = lists:foldl(Fun2, Msg1, NewMsg2),
%%    NoticeMsg2 = <<NoticeMsg/binary, Msg2/binary>>,
    erlang:send_after(1000*1, self(), {apply_async, {?MODULE, do_notice, [Msg1]}}),
    do_notice({Rid, SrvId}, Name, List).

do_notice(Role, NoticeMsg) ->
    notice:broadcast(world, undefined, rumor, NoticeMsg),
    {ok, Role}.

%% 计算积分宝箱
do_award_list(AwardList, TotulCount) ->
    lists:foldl(fun({Id, Status}, Acc) ->
                        NeedNum = holiday_dial_data:get_award_need_num(Id),
                        if
                            Status == 0, TotulCount>=NeedNum ->
                                [{Id, 1}|Acc];
                            true ->
                                [{Id, Status}|Acc]
                        end
                end, [], AwardList).

%% 计算奖励列表与传闻列表
get_award_list(AwardList, Rid) ->
    get_award_list(AwardList, [], [], Rid).
get_award_list([], L, L2, _Rid) ->
    {L, L2};
get_award_list([#holiday_dial_rand_data{award_type = 0, item_id = ItemId, item_num = ItemNum, notice = Notice, notice_rank = NoticeRank}|AwardList], L, L2, Rid) ->
    NewL = [{ItemId, ItemNum}|L],
    NewL2 = case Notice == 0 of
                true ->
                    L2;
                _ -> [{NoticeRank, ItemId, ItemNum}|L2]
            end,
%%    do_mail(NoticeRank, 0, 0, Rid),
    get_award_list(AwardList, NewL, NewL2, Rid);
get_award_list([#holiday_dial_rand_data{award_type = 1, gold_rate = GoldRate, notice = Notice, notice_rank = NoticeRank}|AwardList], L, L2, Rid) ->
    {MowGold, MyGold} = holiday_dial_mgr:call({get_award, GoldRate}),
    NewL2 = case Notice == 0 of
                true ->
                    L2;
                _ -> [{NoticeRank, ?assets_gold, MyGold}|L2]
            end,
%%    do_mail(NoticeRank, MowGold, MyGold, Rid),
    get_award_list(AwardList, [{?assets_gold, MyGold}|L], NewL2, Rid).

%%%% 特等奖 一等奖 二等奖 处理邮件通知
%%do_mail(0, _MowGold, _MyGold, _Rid) ->
%%    ok;
%%do_mail(NoticeRank, MowGold, MyGold, Rid) ->
%%    Content = if
%%                  NoticeRank == 1 ->
%%                      util:fbin(?T("亲爱的领主，今日幸运值爆棚，您在幸运转盘活动中斩获特等奖：三星英雄赫拉整卡，相关奖励已发放至你背包，特意传来此中奖喜讯~"), []);
%%                  NoticeRank == 2 ->
%%                      util:fbin(?T("亲爱的领主，今日幸运值爆棚，奖池奖金为：~w钻石，您在幸运转盘活动中斩获一等奖：~w钻石，相关奖励已发放，特意传来此中奖喜讯~"), [MowGold, MyGold]);
%%                  NoticeRank == 3 ->
%%                      util:fbin(?T("亲爱的领主，今日幸运值爆棚，奖池奖金为：~w钻石，您在幸运转盘活动中斩获二等奖：~w钻石，相关奖励已发放，特意传来此中奖喜讯~"), [MowGold, MyGold]);
%%                  true -> <<>>
%%             end,
%%    Mail = {?T("转盘中奖通知"), Content, [], [], "转盘中奖通知"},
%%    mail:send(Rid, Mail).

%% 转盘计算
do_dial2(0, _RandList, Num, L, TotulCount, DialList, LimitList) ->
    {Num, L, TotulCount, DialList, LimitList};
do_dial2(Count, RandList, Num, L, TotulCount, DialList, LimitList) ->
    %% 1, 去除M次以内比不出的选项
    RandListT = [Rf||Rf = #holiday_dial_rand_data{not_hit_in_m = NotHitInM}<-RandList, NotHitInM=<TotulCount],
    %% 处理活动内只出M次
    RandList1 = check_dial_limit(LimitList, RandListT),
    %% 2, 判断是否必出
    {Zid, RandId, RandData} = 
        case check_must(RandList1, TotulCount, DialList) of
            false ->
                %% 3, 没有必出  去除必不出
                RandList2 = check_no_must(RandList1, TotulCount, DialList),
                RandData1 = util:rand_list(RandList2, #holiday_dial_rand_data.pro),
                Zid1 = RandData1#holiday_dial_rand_data.zid,
                RandId1 = RandData1#holiday_dial_rand_data.id,
                {Zid1, RandId1, RandData1};
            {true, RandId1, RandData1 = #holiday_dial_rand_data{zid = Zid1}} ->
                {Zid1, RandId1, RandData1}
        end,
    NewNum = util:if_true(Num==0, Zid, Num),
    OldCount = case lists:keyfind(RandId, 1, LimitList) of
                   false -> 0;
                   {_, VarTemp} -> VarTemp
               end,
    NewDialList = set_dial_type(RandId, RandListT, DialList, TotulCount),
    do_dial2(Count-1, RandList, NewNum, [RandData|L], TotulCount+1, NewDialList,
             lists:keystore(RandId, 1, LimitList, {RandId, OldCount+1})).

%% 处理奖池类抽中后20次不出奖池类
set_dial_type(RandId, RandListT, DialList, TotulCount) ->
    case lists:keyfind(RandId, #holiday_dial_rand_data.id, RandListT) of
        #holiday_dial_rand_data{award_type = 1} ->
            TypeList = holiday_dial_data:get_award_type(1),
            set_dial_type(TypeList, DialList, TotulCount);
        _ ->
            lists:keystore(RandId, 1, DialList, {RandId, TotulCount})
    end.
set_dial_type([], DialList, _TotulCount) ->
    DialList;
set_dial_type([Id|TypeList], DialList, TotulCount) ->
    set_dial_type(TypeList, lists:keystore(Id, 1, DialList, {Id, TotulCount}), TotulCount).


%% 判断召唤ID活动期间内限制次数
check_dial_limit([], RandList) ->
    RandList;
check_dial_limit([{RandId, Count}|LimitList], RandList) ->
    case lists:keyfind(RandId, #holiday_dial_rand_data.id, RandList) of
        #holiday_dial_rand_data{limit_count = LimitCount} when  LimitCount =/= 0 andalso Count>=LimitCount ->
            check_dial_limit(LimitList, lists:keydelete(RandId, #holiday_dial_rand_data.id, RandList));
        _ ->
            check_dial_limit(LimitList, RandList)
    end.

%% 2, 判断是否必出
check_must(RandList, TotulCount, DialList) ->
    List = [Rf||Rf= #holiday_dial_rand_data{hit_when_m_after = MustCount}<-RandList, MustCount > 0],
    check_must2(List, TotulCount, DialList).
check_must2(_RandList, _TotulCount, []) ->
    false;
check_must2([], _TotulCount, _DialList) ->
    false;
check_must2([Rf = #holiday_dial_rand_data{id = RandId, hit_when_m_after = MustCount}|RandList], TotulCount, DialList) ->
    Count = case lists:keyfind(RandId, 1, DialList) of
        {RandId, Count1} ->
            Count1;
        _ ->
            0
    end,
    case TotulCount>=(Count+MustCount) of
        true -> 
            {true, RandId, Rf};
        _ ->
            check_must2(RandList, TotulCount, DialList)
    end.
%% 3, 去除必不出
check_no_must(RandList, _TotulCount, []) ->
    RandList;
check_no_must([], _TotulCount, _DialList) ->
    [];
check_no_must(RandList, TotulCount, [{RandId, Count}|DialList]) ->
    case lists:keyfind(RandId, #holiday_dial_rand_data.id, RandList) of
        #holiday_dial_rand_data{not_hit_in_m_after = MustCount} when  MustCount =/= 0 andalso TotulCount=<Count+MustCount ->
            check_no_must(lists:keydelete(RandId, #holiday_dial_rand_data.id, RandList), TotulCount, DialList);
        _ ->
            check_no_must(RandList, TotulCount, DialList)
    end.

