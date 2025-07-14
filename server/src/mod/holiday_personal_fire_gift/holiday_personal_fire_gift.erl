%%----------------------------------------------------
%%  个推触发礼包
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_personal_fire_gift).
-export([
    init/0
    ,login/1
    ,push_base_info/1
    ,fire/2
    ,buy/2
    ,time_check/2
]).
-include("common.hrl").
-include("role.hrl").
-include("activity.hrl").
-include("trigger.hrl").
-include("holiday_personal_fire_gift.hrl").
-include("log.hrl").
-include("var.hrl").
-include("dungeon_heaven.hrl").

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 初始化
-spec init() -> #m_holiday_personal_fire_gift{}.
init() -> #m_holiday_personal_fire_gift{}.

%% @doc 登录
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    is_open_dungeon_heaven(Role),
    Now = date:unixtime(),
    set_time(Role, Now),
    set_ico(Role),
    {ok, Role}.

set_ico(#role{m_holiday_personal_fire_gift = #m_holiday_personal_fire_gift{gift_list = []}}) ->
    activity_self:set_activity(?activity_icon_holiday_personal_fire, ?activity_status_end, []);
set_ico(#role{m_holiday_personal_fire_gift = #m_holiday_personal_fire_gift{gift_list = List}}) ->
    Now = date:unixtime(),
    Fun = fun({Id, _, _, _BuyCount, _, _, EndTimeT}, Acc) ->
        case holiday_personal_fire_gift_data:get_gift_info(Id) of
            {_, _ChargeId, _, _} when EndTimeT > Now ->
                [EndTimeT | Acc];
            _ ->
                Acc
        end
    end,
    GList = lists:foldl(Fun, [], List),
    case GList of
        [_ | _] ->
            EndTime = lists:min(GList),
            activity_self:set_activity(?activity_icon_holiday_personal_fire, ?activity_status_start, [EndTime]);
        _ ->
            activity_self:set_activity(?activity_icon_holiday_personal_fire, ?activity_status_end, [])
    end.

%% @doc 礼包信息
-spec push_base_info(#role{}) -> ok.
push_base_info(Role = #role{m_holiday_personal_fire_gift = #m_holiday_personal_fire_gift{gift_list = GiftList}}) ->
    Fun = fun({Id, _, _, BuyCount, _, _, EndTime}, Acc) ->
        case holiday_personal_fire_gift_data:get_gift_info(Id) of
            {_, _ChargeId, _, _} ->
                [{EndTime, BuyCount, Id} | Acc];
            _ ->
                Acc
        end
    end,
    CliInfo = lists:foldl(Fun, [], GiftList),
    set_ico(Role),
    sys_conn:pack_send(28000, {CliInfo}).

%% @doc 判断是否没打开过天界副本
is_open_dungeon_heaven(#role{id = RoleId, m_dun_heaven = #m_dungeon_heaven{chapter_list = L}}) ->
    case lists:keyfind(1, #heaven_chapter.id, L) of
        #heaven_chapter{dun_list = DunList} ->
            case lists:keyfind(1, #heaven_dun.id, DunList) of
                #heaven_dun{state = ?dungeon_heaven_dun_state_combat} ->
                    case lists:keyfind(2, #heaven_dun.id, DunList) of
                        #heaven_dun{state = ?dungeon_heaven_dun_state_none} ->
                            var:set_role_var(RoleId, other, ?var_role_dungeon_heaven_flag, ?true);
                        _ ->
                            skip
                    end;
                _ ->
                    skip
            end;
        _ ->
            skip
    end.

%% @doc 触发处理
-spec fire(#role{}, tuple()) -> #role{}.
fire(Role, #evt_levup{}) ->
    NRole = fire_gift(Role),
    {ok, NRole};
fire(Role, #evt_star_tower_floor_pass{}) ->
    NRole = fire_gift(Role),
    {ok, NRole};
fire(Role, #evt_guild_break_skill{}) ->
    NRole = fire_gift(Role),
    {ok, NRole};
fire(Role, first_dungeon_heaven) -> %% 第一次激活神装副本时触发
    case var:get_var(Role, acc, ?var_fire_first_dungeon_heaven_flag, ?false) of
        ?false ->
            NRole = var:set_var(Role, acc, ?var_fire_first_dungeon_heaven_flag, ?true),
            NRole1 = fire_gift(NRole),
            {ok, NRole1};
        _ ->
            {ok, Role}
    end;
fire(Role, _Evt) ->
    {ok, Role}.

fire_gift(Role = #role{m_holiday_personal_fire_gift = MHolidayPersonalFireGift = #m_holiday_personal_fire_gift{gift_list = GiftList, ext = Ext}}) ->
    Now = date:unixtime(),
    AllGift = holiday_personal_fire_gift_data:gift_list(),
    LimitGiftCount = holiday_personal_fire_gift_data:get_const(limit_gift_count),
    OnceList = list_util:keyfind(once_id, Ext, []),
    Fun1 = fun({Id, FireCond, MappingCond}, {Acc, Acc2}) ->
        case role_misc:check_open_cond(FireCond ++ MappingCond, Role) of
            true ->
                {ZoneId, ChargeId, LimitTime, LimitCount} = holiday_personal_fire_gift_data:get_gift_info(Id),
                %% 已激活的列表不存在同一id，不存在同一zone_id的礼包,且未购买过同一zone_id的礼包，已激活的礼包数量不超过配置数量，才放进激活列表并推送
                case length(Acc) < LimitGiftCount andalso lists:keyfind(ZoneId, 2, Acc) =:= false andalso lists:member(ZoneId, list_util:keyfind(buy_zone_id, Ext, [])) =:= false andalso lists:keyfind(Id, 1, Acc) =:= false of
                    true ->
                        case lists:member(Id, [501, 601, 701, 801]) of %% 写死几个Id只推送一次，不管有没有买过
                            true ->
                                case lists:member(Id, Acc2) of
                                    true ->
                                        {Acc, Acc2};
                                    _ ->
                                        EndTime = Now + LimitTime,
                                        NewAcc1 = lists:keystore(Id, 1, Acc, {Id, ZoneId, ChargeId, 0, LimitCount, Now, EndTime}),
                                        set_time(Id, EndTime, Now),
                                        {NewAcc1, [Id | Acc2]}
                                end;
                            _ ->
                                EndTime = Now + LimitTime,
                                NewAcc2 = lists:keystore(Id, 1, Acc, {Id, ZoneId, ChargeId, 0, LimitCount, Now, EndTime}),
                                set_time(Id, EndTime, Now),
                                {NewAcc2, Acc2}
                        end;
                    _ ->
                        {Acc, Acc2}
                end;
            _ ->
                {Acc, Acc2}
        end
           end,
    {GiftList1, NewOnceList} = lists:foldl(Fun1, {GiftList, OnceList}, AllGift),      %% 根据激活条件和限制条件匹配
    NewExt = lists:keystore(once_id, 1, Ext, {once_id, NewOnceList}),

    NewRole = Role#role{m_holiday_personal_fire_gift = MHolidayPersonalFireGift#m_holiday_personal_fire_gift{gift_list = GiftList1, ext = NewExt}},
    set_ico(NewRole),
    push_base_info(NewRole),
    NewRole.

set_time(#role{m_holiday_personal_fire_gift = #m_holiday_personal_fire_gift{gift_list = List}}, Now) ->
    set_time(List, Now);
set_time([], _Now) -> ok;
set_time([{Id, _, _, _, _, _, EndTime} | List], Now) ->
    set_time(Id, EndTime, Now),
    set_time(List, Now).
set_time(Id, EndTime, Now) ->
    Time = max(1, EndTime - Now),
    role:set_ms_timer({personal_fire_gift, Id}, Time * 1000, {?MODULE, time_check, [Id]}).

%% @doc 定时器处理
-spec time_check(#role{}, pos_integer()) -> {ok, #role{}}.
time_check(Role = #role{m_holiday_personal_fire_gift = MHolidayPersonalFireGift = #m_holiday_personal_fire_gift{gift_list = List, ext = Ext}}, Id) ->
    OldFireChargeIdList = list_util:keyfind(old_fire_charge_id, Ext, []),
    NewExt = case holiday_personal_fire_gift_data:get_gift_info(Id) of
                 {_, ChargeId, _, _} ->
                     lists:keystore(old_fire_charge_id, 1, Ext, {old_fire_charge_id, lists:usort([ChargeId | OldFireChargeIdList])});
                 _ ->
                     Ext
             end,
    NewList = lists:keydelete(Id, 1, List),
    NewRole = Role#role{m_holiday_personal_fire_gift = MHolidayPersonalFireGift#m_holiday_personal_fire_gift{gift_list = NewList, ext = NewExt}},
    set_ico(NewRole),
    push_base_info(NewRole),
    {ok, NewRole}.

%% @doc 购买个推触发礼包
-spec buy(#role{}, map()) -> {ok, #role{}}.
buy(Role = #role{m_holiday_personal_fire_gift = #m_holiday_personal_fire_gift{gift_list = List, ext = Ext}}, Opt = #{package_id := PackageId, sn:=Sn, money:=Money, currency_type := CurrencyType}) ->
    Now = date:unixtime(),
    OldFireChargeIdList = list_util:keyfind(old_fire_charge_id, Ext, []),
    Flag = lists:member(PackageId, OldFireChargeIdList),
    case lists:keyfind(PackageId, 3, List) of
        {Id, ZoneId, PackageId, BuyCount, LimitCount, StartTime, EndTime} when EndTime >= Now ->
            case BuyCount < LimitCount of
                true ->
                    Award = holiday_personal_fire_gift_data:get_award(Id),
                    Gain = format:val_to_gain(Award, holiday_personal_fire_gift_buy),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole = #role{m_holiday_personal_fire_gift = MHolidayPersonalFireGift = #m_holiday_personal_fire_gift{gift_list = NList}}} ->
                            log:log_gain(Gain, Role, NRole, ?LS("个推触发礼包"), util:fbin(?T("个推触发礼包,礼包id:~w 充值id:~w"), [Id, PackageId])),
                            NList1 = case (BuyCount + 1) >= LimitCount of
                                         true ->
                                             role:unset_timer({personal_fire_gift, Id}),
                                             lists:keydelete(Id, 1, NList);
                                         _ ->
                                             lists:keystore(Id, 1, NList, {Id, PackageId, BuyCount + 1, LimitCount, StartTime, EndTime})
                                     end,
                            ZoneIdList = list_util:keyfind(buy_zone_id, Ext, []),
                            NewExt = lists:keystore(buy_zone_id, 1, Ext, {buy_zone_id, [ZoneId | ZoneIdList]}),
                            NewMHolidayPersonalFireGift = MHolidayPersonalFireGift#m_holiday_personal_fire_gift{gift_list = NList1, ext = NewExt},
                            NewRole0 = NRole#role{m_holiday_personal_fire_gift = NewMHolidayPersonalFireGift},
                            Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                            Evts = [#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, #evt_pay_acc{gold = Gold}],
                            NewRole = role_trigger:fire(Evts, NewRole0),
                            set_ico(NewRole),
                            push_base_info(NewRole),
                            {ok, NewRole};
                        _ ->
                            {ok, Role}
                    end;
                _ ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("个推触发礼包超出购买次数，改为充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ when Flag =:= true ->
            {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
            log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("个推触发礼包超时购买，改为充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
            {ok, NRole};
        _ ->
            {ok, Role}
    end.

