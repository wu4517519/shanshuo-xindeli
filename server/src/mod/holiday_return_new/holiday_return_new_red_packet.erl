%%----------------------------------------------------
%% 新版回归活动 -- 回归红包
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_return_new_red_packet).
-export([
    push_red_packet/1
    ,push_red_packet_broadcast/1
    ,red_packet_info/1
    ,send_red_packet/2
    ,get_red_packet/2
    ,get_petard_award/5
    ,push_fire/2
]).
-export([
]).
-include("common.hrl").
-include("role.hrl").
-include("gain.hrl").
-include("avatar.hrl").
-include("holiday_return_new.hrl").
-include("holiday_petard.hrl").
-include("holiday.hrl").


%% @doc 推送红包可领情况
-spec push_red_packet(#role{}) -> ok.
push_red_packet(Role = #role{m_holiday_return_new =#m_holiday_return_new{get_red_count = GetRedCount, get_red_info = GetRedInfo, red_packet_info = RedPacketInfo}}) ->
    Cond = holiday_return_new_data:get_const(red_packet_cond),
    Period = holiday_return_new:calc_period2(Role),
    LimitCount = holiday_return_new_data:get_const(max_day_get_num),
    case role_misc:check_open_cond(Cond, Role) =:= true andalso Period =/= 0 of
        true ->
            case GetRedCount < LimitCount of
                true ->
                    RedPacketList = get_red_packet_list(),
                    Flag = del_take_red(RedPacketList, GetRedInfo),
                    case RedPacketList =/= [] andalso Flag =:= true of
                        true ->
                            sys_conn:pack_send(27912, {2, ?T("有回归玩家发放了全服红包，请点击主城左下角的红包！"), GetRedCount, LimitCount});
                        _ ->
                            List1 = [Id || {Id, Status} <- RedPacketInfo, Status =:= ?holiday_red_packet_take],
                            case List1 of
                                [_ | _] ->
                                    sys_conn:pack_send(27912, {1, ?T("无可领取的红包"), GetRedCount, LimitCount});
                                _ ->
                                    sys_conn:pack_send(27912, {0, ?T("无可领取的红包"), GetRedCount, LimitCount})
                            end
                    end;
                _ ->
                    sys_conn:pack_send(27912, {0, ?T("已超过今日领取上限"), GetRedCount, LimitCount})
            end;
        _->
            sys_conn:pack_send(27912, {0, ?T("活动未开启"), GetRedCount, LimitCount})
    end,
    ok.

%% 去除不可领的红包
del_take_red(RedPacketList, GetRedInfo) ->
    Fun = fun(Id, Acc) ->
        case lists:keyfind(Id, #petard_red_packet.id, Acc) of
            Red = #petard_red_packet{} ->
                Acc -- [Red];
            _ ->
                Acc
        end
           end,
    NewRedPacketList = lists:foldl(Fun, RedPacketList, GetRedInfo),
    case NewRedPacketList of
        [_ | _] ->
            true;
        _ ->
            false
    end.

%% @doc 红包传闻信息
-spec push_red_packet_broadcast(#role{}) -> ok.
push_red_packet_broadcast(_Role) ->
    BroadCastList = sys_env:get(return_red_packet_broadcast, []),
    sys_conn:pack_send(27913, {BroadCastList}),
    ok.

%% @doc 红包界面信息（优先级：自己发的>别人发的，早发>晚发）
-spec red_packet_info(#role{}) -> {ok, #role{}, term(), pos_integer(), pos_integer()}.
red_packet_info(Role = #role{id = Rid, m_holiday_return_new = MHolidayPetard = #m_holiday_return_new{red_packet_info = RedPacketInfo, get_red_info = GetRedInfo}}) ->
    push_red_packet(Role),  %% 每次领取或者查看红包失败都会重新请求界面信息，此时也刷新红包可领情况
    Cond = holiday_return_new_data:get_const(red_packet_cond),
    Period = holiday_return_new:calc_period2(Role),
    case role_misc:check_open_cond(Cond, Role) =:= true andalso Period =/= 0 of
        true ->
            RedPacketTakeList = [Info || Info = {_, Status} <-RedPacketInfo, Status =:= ?holiday_red_packet_take ],
            SelfRedPacketList = lists:keysort(#petard_red_packet.start_time, get_self_red_packet_list(Rid)),
            RedPacketActList = lists:keysort(#petard_red_packet.start_time, get_red_packet_list()),
    
            TakeLength = length(RedPacketTakeList),
            MaxTakeLength = holiday_return_new_data:get_const(max_day_get_num),
            
            Fun1 = fun(#petard_red_packet{id = Id}, Acc) ->     %% 去除已领过的红包
                case lists:member(Id, GetRedInfo) =:= false of
                    true ->
                        [{Id, ?holiday_red_packet_act} | Acc];
                    _ ->
                        Acc
                end
            end,
            SelfLength = max(0, MaxTakeLength - TakeLength),
            SelfRedPacketInfo = lists:sublist(lists:foldl(Fun1, [], SelfRedPacketList), SelfLength),
            RedPacketActInfo = lists:foldl(Fun1, [], RedPacketActList),
            
            
            Length = max(0, MaxTakeLength - TakeLength - length(SelfRedPacketInfo)),        %% 刷新个数 = 总个数- 已领取个数 - 自己发送的可领取个数
            Fun2 = fun(Red = {Id, _}, Acc) ->
                case lists:keyfind(Id, 1, Acc) of
                    false ->
                        Acc;
                    _ ->
                        Acc -- [Red]
                end
            end,
            RedPacketActInfo1 = lists:sublist(lists:foldl(Fun2, RedPacketActInfo, SelfRedPacketInfo), Length),
    
            NewRedPacketInfo = RedPacketTakeList ++ SelfRedPacketInfo ++ RedPacketActInfo1,
            ReturnInfo = covert_info(NewRedPacketInfo),       %% 转换为返回格式
            NewRole = Role#role{m_holiday_return_new = MHolidayPetard#m_holiday_return_new{red_packet_info = NewRedPacketInfo}},
            {ok, NewRole, ReturnInfo, TakeLength, MaxTakeLength};
        _ ->
            {false, ?T("活动未开启")}
    end.

%% 转换为返回格式
covert_info(NewRedPacketInfo) ->
    Fun3 = fun({Id, Status}, Acc) ->
        case ets:lookup(holiday_return_new_red_packet, Id) of
            [#petard_red_packet{msg_id = MsgId, name = Name} | _] ->
                [{Id, MsgId, Name, Status} | Acc];
            _ ->
                Acc
        end
           end,
    ReturnInfo = lists:foldl(Fun3, [], NewRedPacketInfo),       %% 转换为返回格式
    ReturnInfo.

%% 查找可领的红包列表
get_red_packet_list() ->
    Now = date:unixtime(),
    List = ets:match_object(holiday_return_new_red_packet, #petard_red_packet{is_max = ?false, _ = '_'}),
    Fun = fun(#petard_red_packet{end_time = EndTime}) ->
        EndTime > Now
    end,
    NewList = lists:filter(Fun, List),
    NewList.

%% 查找自己发的可领的红包列表
get_self_red_packet_list(Rid) ->
    Now = date:unixtime(),
    List = ets:match_object(holiday_return_new_red_packet, #petard_red_packet{is_max = ?false, rid = Rid, _ = '_'}),
    Fun = fun(#petard_red_packet{end_time = EndTime}) ->
        EndTime > Now
          end,
    NewList = lists:filter(Fun, List),
    NewList.

%% @doc 使用红包道具飘字
-spec push_fire(#role{}, term()) -> ok.
push_fire(#role{id = Rid, m_holiday_return_new =#m_holiday_return_new{get_red_count = GetRedCount}}, SendRid) ->
    case Rid =:= SendRid of
        true ->
            sys_conn:pack_send(27916, {?true, ?T("使用成功,已发送红包!")}),
            ok;
        _ ->
            case GetRedCount < holiday_return_new_data:get_const(max_day_get_num) of
                true ->
                    sys_conn:pack_send(27916, {?true, ?T("有回归玩家发放了红包，请点击主城左下角红包！")}),
                    ok;
                _ ->
                    ok
            end
    end.

%% @doc 发送回归红包
-spec send_red_packet(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
send_red_packet(Role = #role{id = Rid, m_holiday_return_new = #m_holiday_return_new{end_time = EndTime, must_not = MustNot}}, Num) ->
    case holiday_return_new:check_open(Role) of
        {ok, Period} ->
            {NewMustNot, RewardList} = get_petard_award(Period, 0, MustNot, Num, []),
            Gain = format:val_to_gain(RewardList, holiday_return_new_red_packet_send_award),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole = #role{m_holiday_return_new = MH = #m_holiday_return_new{}}} ->
                    case holiday_return_new_mgr:call({get_id, Num}) of
                        {RedId1, RedId2} when is_integer(RedId1) andalso is_integer(RedId2) ->
                            log:log_gain(Gain, Role, NRole, ?LS("回归活动使用红包"), util:fbin(?LS("数量:~w"), [Num])),
                            NewRole = NRole#role{m_holiday_return_new = MH#m_holiday_return_new{must_not = NewMustNot}},
                            PetardRedPacketList = init_red_packet(NewRole, EndTime, [], {RedId1, RedId2}),     %% 初始化红包
                            d_ets_lib:save_d_ets(holiday_return_new_red_packet, PetardRedPacketList),
                            role_group:apply(world, {?MODULE, push_red_packet, []}),     %% 全服推送红包可领情况
                            role_group:apply(world, {?MODULE, push_fire, [Rid]}),     %% 全服推送飘字
                            {ok, NewRole};
                        _ ->
                            {false, ?T("物品使用失败！")}
                    end;
                _ ->
                    {false, ?T("物品使用失败！")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% 初始化红包
init_red_packet(_Role, _EndTime, List, {RedId1, RedId2}) when RedId1 > RedId2 ->
    List;
init_red_packet(Role = #role{m_holiday_return_new = #m_holiday_return_new{period = Period}, id = Rid, name = Name, face_id = FaceId, m_avatar = #m_avatar{used = AvatarBaseId}}, EndTime, List, {RedId1, RedId2}) ->
    Now = date:unixtime(),
    BlessRandList = holiday_return_new_data:bless_msg(Period),
    {MsgId, _, _} = util:rand_list(BlessRandList, 2),
    PEndTime = min(EndTime, Now + ?hour_s(holiday_return_new_data:get_const(effect_time))),
    PetardRedPacket = #petard_red_packet{id = RedId1, rid = Rid, name = Name, face_id = FaceId, avatar_bid = AvatarBaseId, num = 0,
        max_num = holiday_return_new_data:get_const(max_get_num), is_max = ?false, mems = [], must_not = [], start_time = Now,
        end_time = PEndTime, msg_id = MsgId},
    init_red_packet(Role, EndTime, [PetardRedPacket | List], {RedId1 + 1, RedId2}).

%% @doc 领取/查看红包
-spec get_red_packet(#role{}, pos_integer()) -> {ok, #role{}, binary(), pos_integer(), term(), pos_integer(), pos_integer(), pos_integer()} | {false, binary()}.
get_red_packet(Role = #role{id = Rid, name = Name, lev = Lev, face_id = FaceId, m_avatar = #m_avatar{used = AvatarBaseId},
    m_holiday_return_new = MHolidayPetard = #m_holiday_return_new{get_red_count = GetRedCount, red_packet_info = RedPacketInfo, get_red_info = GetRedInfo}},Id ) ->
    Cond = holiday_return_new_data:get_const(red_packet_cond),
    Period = holiday_return_new:calc_period2(Role),
    case role_misc:check_open_cond(Cond, Role) =:= true andalso Period =/= 0 of
        true ->
            LimitNum = holiday_return_new_data:get_const(max_day_get_num),
            case lists:keyfind(Id, 1, RedPacketInfo) of
                {Id, ?holiday_red_packet_act} when GetRedCount < LimitNum ->
                    case holiday_return_new_mgr:call({get_red_packet, Period, Rid, Name, Lev, FaceId, AvatarBaseId, Id}) of
                        {true, Msg, Id, Mems, Num, MaxNum, EndTime, RewardList, SendName, SendFaceId, SendAvatarBid} when RewardList =/= [] ->
                            Gain = format:val_to_gain(RewardList, holiday_return_new_red_packet),
                            case role_gain:do_notice(Role, Gain) of
                                {ok, NRole} ->
                                    log:log_gain(Gain, Role, NRole, ?LS("新版回归活动_打开红包"), util:fbin(?LS("红包id:~w, 获取:~w"), [Id, RewardList])),
                                    NewRedPacketInfo = lists:keystore(Id, 1, RedPacketInfo, {Id, ?holiday_red_packet_take}),
                                    NewMHolidayPetard = MHolidayPetard#m_holiday_return_new{get_red_count = GetRedCount + 1, red_packet_info = NewRedPacketInfo, get_red_info = [Id | GetRedInfo]},
                                    NewRole = NRole#role{m_holiday_return_new = NewMHolidayPetard},
                                    TranNewRedPacketInfo = covert_info(NewRedPacketInfo),
                                    sys_conn:pack_send(27910, {TranNewRedPacketInfo, GetRedCount + 1, LimitNum}),
                                    holiday:push_bid_can_reward(NewRole, ?hd_93042_func_return_exchange),
                                    push_red_packet(NewRole),
                                    {ok, NewRole, Msg, Id, Mems, Num, MaxNum, EndTime, SendName, SendFaceId, SendAvatarBid};
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg};
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg}
                            end;
                        {false, Msg} ->
                            {false, Msg};
                        _ ->
                            {false, ?T("领取失败")}
                    end;
                {Id, ?holiday_red_packet_act} ->
                    {false, ?T("已超过今日领取上限")};
                {Id, ?holiday_red_packet_take} ->
                    case ets:lookup(holiday_return_new_red_packet, Id) of
                        [#petard_red_packet{name = SendName, face_id = SendFaceId, avatar_bid = SendAvatarBid, num = Num, max_num = MaxNum, end_time = EndTime, mems = Mems} | _] ->
                            push_red_packet(Role),
                            {ok, Role, ?T("该红包已领取"), Id, Mems, Num, MaxNum, EndTime, SendName, SendFaceId, SendAvatarBid};
                        _ ->
                            {false, ?T("红包不存在")}
                    end;
                _ ->
                    {false, ?T("无法领取该红包")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% 抽取奖励
get_petard_award(_Period, _Type, MustNot, 0, RewardList) ->
    {MustNot, RewardList};
get_petard_award(Period, Type, MustNot, Num, RewardList) ->
    RandList =
        case Type of
            0 ->
                holiday_return_new_data:firework_award(Period);
            _ ->
                holiday_return_new_data:red_packet_award(Period)
        end,
    Fun = fun({Id, Award, Pro, MustNotCount}, Acc) ->
        Count = list_util:keyfind(Id, MustNot, -1),
        case Count < MustNotCount of
            true ->
                [{Id, Award, Pro} | Acc];
            _ ->
                Acc
        end
    end,
    RandList1 = lists:foldl(Fun, [], RandList),
    case RandList1 of
        [_ | _] ->
            {Id, Award, _Pro} = util:rand_list(RandList1, 3),
            NewMustNot = do_must_not(Period, Type, Id, MustNot),   %% 处理抽中N次后必不出的数据
            NewRewardList = item_lib:merge(RewardList, Award),
            get_petard_award(Period, Type, NewMustNot, Num - 1, NewRewardList);
        _ ->
            get_petard_award(Period, Type, MustNot, Num - 1, RewardList)
    end.

do_must_not(Period, Type, Id, MustNot) ->
    MustNotCount = case Type of
                       0 ->
                           holiday_return_new_data:firework_must_not({Period, Id});
                       _ ->
                           holiday_return_new_data:red_packet_must_not({Period, Id})
                   end,
    case MustNotCount > 0 of
        true ->
            Count = list_util:keyfind(Id, MustNot, 0),
            NewMustNot = lists:keystore(Id, 1, MustNot, {Id, Count + 1}),
            NewMustNot;
        _ ->
            MustNot
    end.

