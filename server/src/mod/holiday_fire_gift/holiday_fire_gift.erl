%%----------------------------------------------------
%% 成长自选商城
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_fire_gift).
-export([
    init/0
    ,login/1
    ,zero_flush/1
    ,ref_gift_list/1
    ,get_info/1
    ,push_point/1
    ,fire/1
    ,apply_timer/1
    ,buy/2
    ,buy_zero/2
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_fire_gift.hrl").
-include("log.hrl").
-include("holiday.hrl").
-include("timer.hrl").
-include("recruit.hrl").
-include("partner.hrl").

%% @doc 初始化
-spec init() -> #m_holiday_fire_gift{}.
init() -> #m_holiday_fire_gift{}.

%% @doc 推送红点
-spec push_point(#role{}) -> ok.
push_point(Role = #role{lev = Lev}) ->
    List = [70,80,105,140],
    case lists:member(Lev, List) of
        true ->
            Timer1 = #timer{id = holiday_fire_gift_point, timeout = 2000, times = 1, m = ?MODULE, f = apply_timer, a = []},  %% 推送红点
            NRole1 = role_timer:set(Timer1, Role),
            NRole1;
        _ ->
            Role
    end.

apply_timer(Role) ->
    sys_conn:pack_send(16606, {?hd_991050_fire_gift, 1}),
    {ok, Role}.

%% @doc 升级和通关副本后开启图标
fire(Role = #role{lev = Lev}) ->
    List1 = [70,80,105,140],
    List2 = [10001,10050,10090,10160,10250],
    MaxDunId = dungeon_heaven_lib:get_max_dun_id(Role),
    case lists:member(Lev, List1) orelse lists:member(MaxDunId, List2) of
        true ->
            role:redirect(Role, 16601, {}),
            ok;
        _ ->
            ok
    end.

%% @doc 登录
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_holiday_fire_gift = #m_holiday_fire_gift{}}) ->
    {ok, Role}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role) ->
    {ok, Role}.

%% @doc 获取商品信息
-spec get_info(#role{}) -> ok.
get_info(Role = #role{m_holiday_fire_gift = MHolidayFireGift = #m_holiday_fire_gift{}}) ->
    sys_conn:pack_send(16606, {?hd_991050_fire_gift, 0}),
    {NewGiftList, NewOldGiftLift} = ref_gift_list(Role),
    NRole = Role#role{m_holiday_fire_gift = MHolidayFireGift#m_holiday_fire_gift{gift_list = NewGiftList, old_gift_list = NewOldGiftLift}},
    Now = date:unixtime(),
    NewGiftList1 = [F || F = #fire_gift_info{end_time = EndTime} <- NewGiftList, Now =< EndTime],
    Fun = fun(#fire_gift_info{id = Id, charge_id = ChargeId, limit_count = LimitCount, buy_count = BuyCount, end_time = EndTime, limit_type = LimitType}, Acc) ->
        {Price, OriginalPrice, ResName, Rank, Icon, AwardList} =  holiday_fire_gift_data:get_gift_info1(Id),
        [{Id, Price, ChargeId, LimitType, BuyCount, LimitCount, OriginalPrice, ResName, Rank, Icon, EndTime, AwardList} | Acc]
    end,
    InfoList = lists:foldl(Fun, [], NewGiftList1),
    {NRole, InfoList}.

%% @doc 刷新礼包信息
-spec ref_gift_list(#role{}) -> list().
ref_gift_list(Role = #role{m_holiday_fire_gift = #m_holiday_fire_gift{gift_list = GiftList, old_gift_list = OldGiftLift}}) ->
    AllGift = holiday_fire_gift_data:gift_list(),
    Fun1 = fun({Mid, CondList}, Acc) ->
        case check_cond(Role, CondList) of
            true ->
                [Mid | Acc];
            _ ->
                Acc
        end
           end,
    AllGift1 = lists:foldl(Fun1, [], AllGift),      %% 所有已激活的id
    Fun2 = fun(Fg = #fire_gift_info{id = Fid}, {Gl, Ogl}) ->
        case lists:member(Fid, AllGift1) of
            true ->
                {ChargeId, _, LimitCount, Loop, LimitType} = holiday_fire_gift_data:get_gift_info(Fid),
                NewFg = Fg#fire_gift_info{charge_id = ChargeId, limit_count = LimitCount, is_loop = Loop, limit_type = LimitType},
                {[NewFg | Gl], Ogl};
            _ ->
                {Gl, lists:keystore(Fid, #fire_gift_info.id, Ogl, Fg)}
        end
           end,
    {GiftList1, OldGiftLift1} = lists:foldl(Fun2, {[], OldGiftLift}, GiftList),      %% 将不再满足条件的礼包放入已激活过的礼包列表
    Now = date:unixtime(),
    Fun3 = fun(Mid, Acc) ->
        case lists:keyfind(Mid, #fire_gift_info.id, Acc) of
            false ->
                {ChargeId, PeriodTime, LimitCount, Loop, LimitType} = holiday_fire_gift_data:get_gift_info(Mid),
                Acc1 = lists:keystore(Mid, #fire_gift_info.id, Acc, #fire_gift_info{id = Mid, charge_id = ChargeId, start_time = Now, end_time = Now + PeriodTime, buy_count = 0, limit_count = LimitCount, is_loop = Loop, limit_type = LimitType, ext = []}),
                Acc1;
            _ ->
                Acc
        end
           end,
    GiftList2 = lists:foldl(Fun3, GiftList1, AllGift1),      %% 将新激活的礼包放入已激活列表
    Fun4 = fun(F = #fire_gift_info{id = Id4, end_time = EndTime4, buy_count = BuyCount4, limit_count = LimitCount4, is_loop = Loop4, limit_type = LimitType4},
            Acc1) ->
        case Now > EndTime4 of
            true ->     %% 已过期，判断循环
                case Loop4 =:= ?true of
                    true ->     %% 循环，计算新的开始、过期时间
                        {ChargeId, PeriodTime, LimitCount, Loop, LimitType} = holiday_fire_gift_data:get_gift_info(Id4),
                        NewStartTime = Now - ((Now - EndTime4) rem PeriodTime),
                        NewEndTime = NewStartTime + PeriodTime,
                        case LimitType4 =:= ?fire_limit_all of
                            true ->     %% 永久限购:未买满则保留已买次数并循环，买满则不动
                                case BuyCount4 < LimitCount4 of
                                    true ->
                                        [F#fire_gift_info{charge_id = ChargeId, start_time = NewStartTime, end_time = NewEndTime,
                                            limit_count = LimitCount, is_loop = Loop, limit_type = LimitType, ext = []} | Acc1];
                                    _ ->
                                        [F | Acc1]
                                end;
                            _ ->    %% 非永久限购:循环时清空已购买次数
                                [F#fire_gift_info{charge_id = ChargeId, start_time = NewStartTime, end_time = NewEndTime,
                                    buy_count = 0, limit_count = LimitCount, is_loop = Loop, limit_type = LimitType, ext = []} | Acc1]
                        end;
                    _ ->    %% 已过期，不循环也不动
                        [F | Acc1]
                end;
            _ ->    %% 未过期，不动
                [F | Acc1]
        end
           end,
    GiftList3 = lists:foldl(Fun4, [], GiftList2),       %%  判断礼包时间信息
    {GiftList3, OldGiftLift1}.

%% 条件判断，增加了新条件后要在这里匹配
check_cond(_Role, []) ->
    true;
check_cond(Role = #role{lev = Lev}, [{lev, Val} | T]) ->
    case Lev >= Val of
        true ->
            check_cond(Role, T);
        _ ->
            false
    end;
check_cond(Role = #role{m_recruit = #m_recruit{all_score = AllScore}}, [{all_score, Val1, Val2} | T]) ->
    case AllScore >= Val1 andalso AllScore =< Val2 of
        true ->
            check_cond(Role, T);
        _ ->
            false
    end;
check_cond(Role = #role{}, [{dun_id, Val1, Val2} | T]) ->
    MaxDunId = dungeon_heaven_lib:get_max_dun_id(Role),
    case MaxDunId >= Val1 andalso MaxDunId =< Val2 of
        true ->
            check_cond(Role, T);
        _ ->
            false
    end;
check_cond(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}}, [{have_partner_star, Star} | T]) ->
    case lists:keymember(Star, #partner.star, PartnerList) of
        true ->
            check_cond(Role, T);
        _ ->
            false
    end;
check_cond(Role = #role{}, [Cond | T]) ->
    ?ERR("成长自选商城条件匹配~w出错", [Cond]),
    check_cond(Role, T).

%% @doc 购买触发礼包
-spec buy(#role{}, map()) -> {ok, #role{}}.
buy(Role = #role{m_holiday_fire_gift = #m_holiday_fire_gift{gift_list = GiftList, old_gift_list = OldGiftList}}, Opt = #{package_id := PackageId, sn:=Sn, money:=Money}) ->
    case lists:keyfind(PackageId, #fire_gift_info.charge_id, GiftList) of
        F = #fire_gift_info{id = Id, buy_count = BuyCount, limit_count = LimitCount} ->
            case BuyCount < LimitCount of
                true ->
                    Award = holiday_fire_gift_data:get_award(PackageId),
                    Gain = format:val_to_gain(Award, holiday_fire_gift),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, Role1 = #role{m_holiday_fire_gift = MHolidayFireGift}} ->
                            log:log_gain(Gain, Role, Role1, ?LS("触发礼包"), util:fbin(?T("触发礼包直购,礼包id:~w 充值id:~w"), [Id, PackageId])),
                            NewGiftList = lists:keystore(Id, #fire_gift_info.id, GiftList, F#fire_gift_info{buy_count = BuyCount + 1}),
                            NewRole = Role1#role{m_holiday_fire_gift = MHolidayFireGift#m_holiday_fire_gift{gift_list = NewGiftList}},
                            {NRole, InfoList} = get_info(NewRole),
                            sys_conn:pack_send(27800, {InfoList}),
                            {ok, NRole};
                        _ ->
                            ?ERR("【~ts】因未知原因购买触发礼包失败~w ~w ~w", [Role#role.name, PackageId, Id, Award]),
                            {ok, Role}
                    end;
                _ ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("触发礼包无法购买，改为充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            case lists:keyfind(PackageId, #fire_gift_info.charge_id, OldGiftList) of
                #fire_gift_info{} ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("触发礼包无法购买，改为充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole};
                _ ->
                    {ok, Role}
            end
    end.

%% @doc 0元购买触发礼包
-spec buy_zero(#role{}, integer()) -> {ok, #role{}}.
buy_zero(Role = #role{m_holiday_fire_gift = #m_holiday_fire_gift{gift_list = GiftList}}, PackageId) ->
    case lists:keyfind(PackageId, #fire_gift_info.charge_id, GiftList) of
        F = #fire_gift_info{id = Id, buy_count = BuyCount, limit_count = LimitCount} ->
            case BuyCount < LimitCount of
                true ->
                    Award = holiday_fire_gift_data:get_award(PackageId),
                    Gain = format:val_to_gain(Award, holiday_fire_gift),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, Role1 = #role{m_holiday_fire_gift = MHolidayFireGift}} ->
                            log:log_gain(Gain, Role, Role1, ?LS("触发礼包"), util:fbin(?T("触发礼包直购,礼包id:~w 充值id:~w"), [Id, PackageId])),
                            NewGiftList = lists:keystore(Id, #fire_gift_info.id, GiftList, F#fire_gift_info{buy_count = BuyCount + 1}),
                            NewRole = Role1#role{m_holiday_fire_gift = MHolidayFireGift#m_holiday_fire_gift{gift_list = NewGiftList}},
                            {NRole, InfoList} = get_info(NewRole),
                            charge_mall:push_point(NewRole),
                            sys_conn:pack_send(27800, {InfoList}),
                            {ok, NRole};
                        _ ->
                            ?ERR("【~ts】因未知原因购买触发礼包失败~w ~w ~w", [Role#role.name, PackageId, Id, Award]),
                            {false, ?T("购买失败")}
                    end;
                _ ->
                    {false, ?T("该礼包已达购买次数上限")}
            end;
        _ ->
            {false, ?T("该礼包不可购买")}
    end.


