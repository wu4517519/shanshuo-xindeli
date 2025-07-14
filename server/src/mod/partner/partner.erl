%%----------------------------------------------------
%% "英雄"
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(partner).
-export([
    gm_set_overdue_time/2
    ,gm_set_partner_start/3
    ,gm_add_partner_star/5
    ,gm_del_partner_skill_pos/3
    ,init/0
    ,init_role_partner/1
    ,login/1
    ,add_partners/3
    ,add_partners/5
    ,partner_lev_up/2
    ,get_max_lev/1
    ,partner_break/2
    ,partner_star/5
    ,next_attr/2
    ,do_ref_partner/2
    ,partner_compound/3
    ,lock/4
    ,add_max/1
    ,init_partner/3
    ,init_partner/5
    ,has_partner_by_bid/2
    ,check_formation_id/2
    ,convert_partner/3
    ,holiday_convert_partner/5
    ,get_bag_num/1
    ,is_lock/3
    ,max_star/1
    ,set_overdue_timer/1
    ,overdue/1
    ,calc_hd_3030_var/1
]).
-export([
    push_new_partner/2
    ,push_ref_partner/2
    ,push_all_partner/1
    ,push_all_partner2/1
    ,push_all_partner_attr/2
    ,push_ref_partners/2
    ,to_partner_info_p/1
    ,to_partner_info_share_p/1
    ,push_ref_new_partner/2
    ,push_partner_bag/1
    ,push_all_partner_list/2
    ,check_star_limit/2,log_partner_num/1
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("attr.hrl").
-include("mail.hrl").
-include("log.hrl").
-include("trigger.hrl").
-include("gain.hrl").
-include("item.hrl").
-include("formation.hrl").
-include("assets.hrl").
-include("holiday.hrl").
-include("market.hrl").
-include("timer.hrl").
-include("var.hrl").

-define(partner_lev_up_lev, 5).

%% GM修改伙伴星级
gm_set_partner_start(Role = #role{partner_bag = PB = #partner_bag{partner_list = PartnerList}}, Id, Star) ->
    case lists:keyfind(Id, #partner.id, PartnerList) of
        P = #partner{bid = Bid, star = OldStar, lev = OldLev} ->
            NP = P#partner{star = Star, lev = min(OldLev, partner_data:get_star_max_lev({Bid, Star}))},
            NewP = partner_lib:calc_attr(Role, NP),
            Newlist = lists:keystore(Id, #partner.id, PartnerList, NewP),
            NewPB = PB#partner_bag{partner_list = Newlist},
            NewRole0 = Role#role{partner_bag = NewPB},
            push_ref_partner(NewRole0, NewP),
            NewRole1 = partner_lib:ref_formation_attr(NewRole0, Id),
            NewRole2 = resonate_lib:do_fire_calc(NewRole1, Id),
            ?INFO("[~ts]GM修改伙伴星级:~w", [Role#role.name, {Id, OldStar, Star, OldLev}]),
            {ok, NewRole2};
        _ ->
            ?INFO("[~ts]GM尝试修改伙伴id为~w的伙伴星级失败，没有该伙伴", [Role#role.name, Id]),
            {ok, Role}
    end.

%% GM删除天赋技能位置
gm_del_partner_skill_pos(Role = #role{partner_bag = PB = #partner_bag{partner_list = PartnerList}}, Id, Pos) ->
    case lists:keyfind(Id, #partner.id, PartnerList) of
        P = #partner{bid = Bid, dower_skill = Skills} ->

            NewDowerSkill = lists:keydelete(Pos, 1, Skills),
            NewP = partner_lib:calc_attr(Role, P#partner{dower_skill = NewDowerSkill}),
            NewRole = Role#role{partner_bag = PB#partner_bag{partner_list = lists:keyreplace(Id, #partner.id, PartnerList, NewP)}},

            push_ref_partner(NewRole, NewP),
            ?INFO("[~ts]GM修改伙伴天赋技能:~w", [Role#role.name, {Id, Bid, Pos, Skills}]),
            {ok, NewRole};
        _ ->
            ?INFO("[~ts]GM修改伙伴天赋技能~w失败，没有该伙伴", [Role#role.name, Id]),
            {ok, Role}
    end.

%% gm增加指定星级的伙伴
gm_add_partner_star(Role  = #role{item_next_id = NextId, partner_bag = PartnersBag}, Bid, Star, BreakLev, Lev) ->
    BaseData = partner_data:get_base(Bid),
    NewPartnerT = #partner{} = partner:init_partner(Role, BaseData, NextId, Lev, Star),
    NewPartner = partner_lib:calc_attr(Role, NewPartnerT#partner{break_lev = BreakLev}),
    NewPartnerList = [NewPartner | PartnersBag#partner_bag.partner_list],
    NewPB = PartnersBag#partner_bag{partner_list = NewPartnerList},
    NewRole = Role#role{partner_bag = NewPB, item_next_id = NextId + 1},
    partner:push_new_partner(NewRole, [NewPartner]),
    ?INFO("[~ts]GM增加指定星级伙伴:~w", [Role#role.name, {Bid, Star, BreakLev, Lev}]),
    {ok, NewRole}.

%% GM设过期时间
gm_set_overdue_time(Role = #role{partner_bag = PB = #partner_bag{partner_list = PartnerList}}, Min) ->
    Now = date:unixtime(),
    Fun = fun(P = #partner{end_time = EndTime}, Acc) when EndTime =/= 0 ->
            NewP = P#partner{end_time = Now + ?minu_s(Min)},
            push_ref_partner(Role, NewP),
            [NewP | Acc];
        (P, Acc) ->
            [P | Acc]
    end,
    NewPL = lists:foldl(Fun, [], PartnerList),
    Role1 = Role#role{partner_bag = PB#partner_bag{partner_list = NewPL}},
    NRole = set_overdue_timer(Role1),
    {ok, NRole}.

%% 初始化
-spec init() -> #partner_bag{}.
init() ->
    #partner_bag{
       ver = ?PARTNER_BAG_VER
       ,num = partner_data:get_constant(initial_herobag_num)
       ,partner_field = #partner_field{}
      }.

%% 英雄初始化
-spec init_role_partner(#role{}) -> #role{}.
init_role_partner(Role = #role{platform = <<"verifyios">>}) ->
    Bids = list_util:rand_more(partner_data:list(), util:rand(2, 6)),
    do_init_role_partner(Bids, Role);
init_role_partner(R1 = #role{sex = Sex}) ->
    InitPartner = util:if_true(Sex == ?sex_male, ?partner_init_id_male, ?partner_init_id_woman),
    case add_partners(R1, InitPartner, init) of
        {false, _Msg} -> R1;
        NewRole -> NewRole
    end.
do_init_role_partner([], Role) ->
    Role;
do_init_role_partner([Bid | T], Role) ->
    NRole = 
    case add_partners(Role, Bid, init) of
        {false, _Msg} -> Role;
        NewRole -> NewRole
    end,
    do_init_role_partner(T, NRole).

%% 登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{lev = RoleLev, type = Type, partner_bag = PartnersBag = #partner_bag{buy_num = BuyNum, partner_list = L, partner_had = HasPartners}}) ->
    Fun = fun(#partner{bid = PartnerBid, star = Star, end_time = 0}, Acc) ->
            case lists:keyfind(PartnerBid, 1, Acc) of
                {PartnerBid, Likes, CommentNum, OldStar} ->
                    NewStar = max(OldStar, Star),
                    lists:keyreplace(PartnerBid, 1, Acc, {PartnerBid, Likes, CommentNum, NewStar});
    %%                [{PartnerBid, Likes, CommentNum, NewStar} | Acc];
                _ ->
                    [{PartnerBid, 0, 0, Star} | Acc]
            end;
        (_, Acc) -> Acc
    end,
    NewHasPartners = lists:foldl(Fun, HasPartners, L),
    NewNum = partner_data:get_constant(initial_herobag_num) + BuyNum * 5,  %% 增加了初始化的格子数
    NewL = [partner_lib:calc_attr(Role, P) || P <- L],
    Role1 = Role#role{partner_bag = PartnersBag#partner_bag{num = NewNum, partner_had = NewHasPartners, partner_list = NewL}},
    NRole = case Type == robot of
                true -> Role1;
                _ ->
                    LogRole =
                    case var:get_var(Role1, day, ?var_day_partner_num_log_flag, ?false) of
                        ?false when RoleLev >= 15 ->
%%                            log_partner_num(Role1),
                            var:set_var(Role1, day, ?var_day_partner_num_log_flag, ?true);
                        _ ->
                            Role1
                    end,
                    {ok, HolidayVarRole} = calc_hd_3030_var(LogRole),
                    set_overdue_timer(HolidayVarRole)
            end,
    {ok, NRole}.
calc_hd_3030_var(Role = #role{p_bag = Bag, partner_bag = #partner_bag{partner_list = PL}}) ->
    case holiday_lib:get_open_holiday([?hd_3030_partner_rebirth, ?hd_93030_partner_rebirth, ?hd_993030_partner_rebirth]) of
        #holiday{} ->
            case var:get_var(Role, other, ?var_other_is_rebirth_phoenix_pan_join, ?false) of
                ?false ->
                    case [{BidT, StarT} || #partner{bid = BidT, star = StarT, end_time = EndTimeT} <- PL, BidT == 30507 andalso (StarT >= 10) andalso EndTimeT == 0] of
                        [] ->
                            SkinIds = partner_data:get_constant(reborn_skin_id),
                            case partner_skin:has_skin(Role, [SkinIdT || {SkinIdT, _} <- SkinIds]) of
                                true ->
                                    {ok, var:set_var(Role, other, ?var_other_is_rebirth_phoenix_pan_join, 3)};
                                _ ->
                                    ItemIds = [ItemIdT || {_, ItemIdT} <- SkinIds],
                                    ItemNum = lists:sum([begin case package:count(by_base_id, Bid, Bag) of
                                                                   {_, CountT} -> CountT;
                                                                   _ -> 0
                                                               end end|| Bid <- ItemIds]),
                                    case ItemNum > 0 of
                                        true -> {ok, var:set_var(Role, other, ?var_other_is_rebirth_phoenix_pan_join, 3)};
                                        _ -> {ok, var:set_var(Role, other, ?var_other_is_rebirth_phoenix_pan_join, 2)}
                                    end
                            end;
                        _ ->
                            {ok, var:set_var(Role, other, ?var_other_is_rebirth_phoenix_pan_join, ?true)}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 计算伙伴数量日志
log_partner_num(Role = #role{partner_bag = #partner_bag{partner_list = L}}) ->
    PartnerStarNum = calc_partner_star_num(Role, L, []),
    WorldLev = world_lev:get_world_lev(),
    Msg = util:fbin(?LS("~w"), [WorldLev]),
    Item4Num = calc_partner_item_star_num(Role, 4),
    Item5Num = calc_partner_item_star_num(Role, 5),
    Old4Num = list_util:keyfind(4, PartnerStarNum, 0),
    NewPartnerStarNum1 = lists:keystore(4, 1, PartnerStarNum, {4, Old4Num + Item4Num}),
    Old5Num = list_util:keyfind(5, NewPartnerStarNum1, 0),
    NewPartnerStarNum2 = lists:keystore(5, 1, NewPartnerStarNum1, {5, Old5Num + Item5Num}),
    ?DEBUG("PartnerStarNum = ~w", [NewPartnerStarNum2]),
    [catch log:save(log_partner_num, {Role, Star, Num, Msg}) || {Star, Num} <- NewPartnerStarNum2].
calc_partner_star_num(_Role, [], StarNums) -> StarNums;
calc_partner_star_num(Role, [_P = #partner{star = Star} | L], StarNums) when Star > 3 ->
    OldNum = list_util:keyfind(Star, StarNums, 0),
    NewStarNums = lists:keystore(Star, 1, StarNums, {Star, OldNum + 1}),
    calc_partner_star_num(Role, L, NewStarNums);
calc_partner_star_num(Role, [_ | L], StarNums) ->
    calc_partner_star_num(Role, L, StarNums).
calc_partner_item_star_num(#role{p_bag = Bag}, 4) ->
    Items = partner_data:get_constant(hero_fragment_sign_star_4),
    ItemCount = lists:sum([begin case package:count(by_base_id, Bid, Bag) of
        {_, CountT} -> CountT;
        _ -> 0
    end end|| Bid <- Items]),
    round((ItemCount / 30) * 100) / 100;
calc_partner_item_star_num(#role{p_bag = Bag}, 5) ->
    Items = partner_data:get_constant(hero_fragment_sign_star_5),
    ItemCount = lists:sum([begin case package:count(by_base_id, Bid, Bag) of
        {_, CountT} -> CountT;
        _ -> 0
    end end|| Bid <- Items]),
    round((ItemCount / 50) * 100) / 100;
calc_partner_item_star_num(_Role, _Star) ->
    0.

%% @doc 锁定英雄
-spec lock(#role{}, pos_integer(), pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
lock(Role, PartnerId, LockType, Type) ->
    case partner_lib:get_partner(Role, PartnerId) of
        P = #partner{is_lock = Locks} ->
            case lists:keyfind(LockType, 1, Locks) of
                {_, ?true} when Type =/= ?false ->
                    {false, ?T("该英雄已锁定")};
                {_, ?false} when Type =/= ?true ->
                    {false, ?T("该英雄已解锁")};
                _ when Type ==?false orelse Type == ?true ->
                    NewLocks = lists:keystore(LockType, 1, Locks, {LockType, Type}),
                    NewPartner = P#partner{is_lock = NewLocks},
                    NowRole = do_ref_partner(Role, NewPartner),
                    {ok, NowRole}
            end;
        _ ->
            {false, ?T("找不到该英雄")}
    end.

%% @doc 判断英雄是否锁定中
-spec is_lock(#role{}, list() | integer(), list() | integer()) -> true | {false, binary()}.
is_lock(_Role, [], _LockTypes) -> true;
is_lock(Role, [PartnerId|Ids], LockTypes) ->
    case is_lock(Role, PartnerId, LockTypes) of
        {false, Msg} -> {false, Msg};
        _ -> is_lock(Role, Ids, LockTypes)
    end;
is_lock(_Role, _PartnerId, []) -> true;
is_lock(Role, PartnerId, [LockType|LockTypes]) ->
    case is_lock(Role, PartnerId, LockType) of
        {false, Msg} -> {false, Msg};
        _ -> is_lock(Role, PartnerId, LockTypes)
    end;
is_lock(Role, PartnerId, LockType) ->
    case partner_lib:get_partner(Role, PartnerId) of
        #partner{is_lock = Locks, name = Name} ->
            case lists:keyfind(LockType, 1, Locks) of
                {_, ?true} when LockType == ?partner_lock_type_1 ->
                    {false, util:fbin(?T("英雄~ts已锁定"), [Name])};
                {_, ?true} when LockType == ?partner_lock_type_2 ->
                    {false, util:fbin(?T("英雄~ts置换操作未完成"), [Name])};
                _ ->
                    true
            end;
        _ ->
            {false, ?T("找不到该英雄")}
    end.

%% @doc 英雄扩容
-spec add_max(#role{}) -> {ok, #role{}} | {false, binary()}.
add_max(Role = #role{partner_bag = PB = #partner_bag{buy_num = BuyNum, num = Num}}) ->
    NewNum = Num + get_bag_num(Role),
    case partner_data:get_buy_num_info(BuyNum + 1) of
        {Expend, AddNum} ->
            Loss = format:val_to_loss(Expend, partner_add_max),
            case role_gain:do(Role, Loss) of
                {ok, NRole} ->
                    log:log_gain(Loss, Role, NRole, ?log_partner_add_max, util:fbin("英雄 ~w", [BuyNum])),
                    NewRole = NRole#role{partner_bag = PB#partner_bag{buy_num = BuyNum + 1, num = Num + AddNum}},
                    {ok, NewRole, NewNum + AddNum, BuyNum + 1};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("已达扩容上限")}
    end.

%% @doc 获取英雄
-spec add_partners(#role{}, pos_integer(), atom()) -> #role{}.
add_partners(Role, Id, FromFlag) ->
    case partner_data:get_base(Id) of
        #partner_base_data{init_star = InitStar} ->
            add_partners(Role, Id, FromFlag, 1, InitStar);
        _ ->
            ?ERR("add partner bid error ~w",[Id]),
            {false, ?T("没有该英雄配置")}
    end.

%% @doc 获取英雄
-spec add_partners(#role{}, pos_integer(), atom(), pos_integer(), pos_integer()) -> #role{}.
add_partners(Role, Id, FromFlag, InitLev, InitStar) ->
    notice_extra_partner_add(Role, Id, ?false, FromFlag, InitStar),
    do_add_partner(Role, Id, InitLev, InitStar).

do_add_partner(Role = #role{id = _Rid, name = _RoleName, item_next_id = NextId, partner_bag = PartnersBag = #partner_bag{num = Num, partner_list = List, partner_had = HasPartners}}, PartnerBid, InitLev, InitStar) ->
    NewNum = Num + get_bag_num(Role),
    case NewNum > length(List) of
        true ->
            case partner_data:get_base(PartnerBid) of
                BaseData = #partner_base_data{camp_type = CampType} ->
                    NewPartner = #partner{} = init_partner(Role, BaseData, NextId, InitLev, InitStar),
                    NewPartnerList = [NewPartner | PartnersBag#partner_bag.partner_list],
                    NewPB = PartnersBag#partner_bag{partner_list = NewPartnerList, partner_had = add_partner_had(HasPartners, PartnerBid, InitStar)},
                    Role1 = Role#role{partner_bag = NewPB, item_next_id = NextId + 1},
                    FireRole = role_trigger:fire(#evt_partner{}, Role1),
                    NRole = role_looks:activate(FireRole, PartnerBid, InitStar),
                    push_new_partner(NRole, [NewPartner]),
                    catch log:save(log_partner, {Role, NewPartner}),
                    Evts = [#evt_partner{ext = #{star => InitStar, camp_type => CampType}}, #evt_partner_star{star = InitStar},
                        #evt_partner_add_new{star = InitStar}, #r_evt_partner_get{cache = #{bid => PartnerBid, star => InitStar}},
                        #evt_add_new_partner_bi_bid{bid = PartnerBid, star = InitStar}],
                    NRole1 = case InitStar =:= 5 of
                                 true ->
                                     role_weekly:fire(NRole, {add_partner, [PartnerBid]});
                                 _ ->
                                     NRole
                             end,
                    NewRoleT = role_trigger:fire(Evts, NRole1),
                    case get(draw_process_partners) of
                        L when is_list(L) ->
                            put(draw_process_partners, [{PartnerBid, InitStar} | L]);
                        _ -> ok
                    end,
                    NewRoleT;
                _ ->
                    ?ERR("add partner bid error ~w",[PartnerBid]),
                    {false, ?T("没有该英雄配置")}
            end;
        _ ->
            {false, ?T("英雄背包已满, 不能获取英雄")}
    end.
add_partner_had(HasPartners, PartnerBid, InitStar) ->
    case lists:keyfind(PartnerBid, 1, HasPartners) of
        {PartnerBid, _, _, OldStar} when InitStar =< OldStar -> HasPartners;
        {PartnerBid, Likes, CommentNum, _OldStar} -> lists:keystore(PartnerBid, 1, HasPartners, {PartnerBid, Likes, CommentNum, InitStar});
        _ -> lists:keystore(PartnerBid, 1, HasPartners, {PartnerBid, 0, 0, InitStar})
    end.
%% 英雄初始化
init_partner(Role, P = #partner_base_data{init_lev = InitLev, init_star = InitStar}, NextId) ->
    init_partner(Role, P, NextId, InitLev, InitStar).
init_partner(Role, #partner_base_data{bid = Bid, name = Name, camp_type = CampType, type = PartnerType, rare_type = RareType},
    NextId, SetLev, InitStar)  ->
    Skills = partner_data:get_skills({Bid, InitStar}),
    Skills2 = partner_lib:get_partner_cfg_skill(Skills, 99999999),
    P1 = #partner{id = NextId, bid = Bid, camp_type = CampType, lev = SetLev, name = Name ,star = InitStar, type = PartnerType,
        skills = Skills2, rare_type = RareType, step_attr = #attr{}, add_star = InitStar},
    partner_lib:calc_attr(Role, P1).

notice_extra_partner_add(_Role, PartnerBid, IsChips, Source, InitStar) ->
    case lists:member(Source, [init, make_recruit, partner_compose]) of
        false ->
            case Source == partner_compose_special of
                true ->
                    sys_conn:pack_send(11095, {PartnerBid, IsChips, InitStar, ?true});
                _ ->
                    sys_conn:pack_send(11095, {PartnerBid, IsChips, InitStar, ?false})
            end;
        true ->
            ok
    end.

%% 英雄数据变化是重新计算全体英雄属性
do_ref_partner(Role = #role{partner_bag = PB = #partner_bag{partner_list = PartnerList}}, Partner) ->
    NewPartner = #partner{id = PartnerId} = partner_lib:calc_attr(Role, Partner),
    NewPB = PB#partner_bag{partner_list = lists:keystore(PartnerId, #partner.id, PartnerList, NewPartner)},
    NewRole0 = Role#role{partner_bag = NewPB},
    push_ref_partner(NewRole0, NewPartner),
    NewRole = partner_lib:ref_formation_attr(NewRole0, PartnerId),
    NewRole.

%% 升级
-spec partner_lev_up(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
partner_lev_up(Role, PartnerId) ->
    case check_can_lev_up(Role, PartnerId) of
        {ok, P = #partner{bid = PartnerBid, lev = Lev}, Expend, UpLev} ->
            Loss = format:val_to_loss(Expend, partner_lev_up),
            case role_gain:do(Role, Loss) of
                {ok, NRole} ->
                    NewPartner = P#partner{lev = Lev+UpLev},
                    NewRole1 = do_ref_partner(NRole, NewPartner),
                    NewRole2 = cystal_resonate:fire(NewRole1),
                    NewRole = role_trigger:fire([#evt_partner_levelup{bid = PartnerBid, lev = Lev+UpLev}, #evt_partner{}], NewRole2),
                    log:log_gain(Loss, Role, NewRole, ?log_partner_lev_up, util:fbin("英雄升级, id:~w, bid:~w, lev:~w  uplev:~w", [PartnerId, PartnerBid, Lev, UpLev])),
                    log:save(partner, {NewRole, P, NewPartner, ?T("升级"), util:fbin("~w级", [NewPartner#partner.lev])}),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end;
        {false, Msg} ->
            {false, Msg}
    end.
check_can_lev_up(Role = #role{assets = #assets{coin = Coin, hero_exp = Exp}}, PartnerId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        #partner{end_time = EndTime} when EndTime =/= 0 ->
            {false, ?T("赋能英雄不能升级")};
        #partner{resonate_lev = ResLev} when ResLev =/= 0 ->
            {false, ?T("共鸣英雄不能升级")};
        P = #partner{lev = Lev} when Lev >= 60 ->
             case check_max_lev(P) of
                 false ->
                     case partner_data:get_lev_expend(Lev) of
                         Expend = [_|_] ->
                             {ok, P, Expend, 1};
                         _ ->
                             {false, ?T("参数错误")}
                     end;
                 _ ->
                     {false, ?T("已满级")}
             end;
        P = #partner{lev = Lev} ->
            MaxLev = get_max_lev(P),
            case Lev >= MaxLev of
                false ->
                    {Expend, UpLev} = get_partner_lev_p_expend({Coin, Exp, 0, 0}, Lev, MaxLev, ?partner_lev_up_lev, [], 0),
                    {ok, P, Expend, UpLev};
                _ ->
                    {false, ?T("已满级")}
            end;
        _ ->
            {false, ?T("找不到该英雄")}
    end.

get_partner_lev_p_expend(_, Lev, MaxLev, LimitLevUp, Expends, UpLev) when LimitLevUp == UpLev orelse Lev == MaxLev ->
    {Expends, UpLev};
get_partner_lev_p_expend({Coin, Exp, ExpendCoin, ExpendExp}, Lev, MaxLev, LimitLevUp, Expends, UpLev) ->
    ?DEBUG("一键升级:~w", [{Lev, MaxLev, LimitLevUp, UpLev, {Coin, Exp, ExpendCoin, ExpendExp}}]),
    Expend = partner_data:get_lev_expend(Lev),
    NeedCoin = list_util:keyfind(?assets_coin, Expend, 0),
    NeedExp = list_util:keyfind(?assets_hero_exp, Expend, 0),
    NExpendCoin = ExpendCoin + NeedCoin,
    NExpendExp = ExpendExp + NeedExp,
    NExpends = item_lib:merge(Expend, Expends),
    case Coin < NExpendCoin orelse Exp < NExpendExp of
        true when Expends == [] -> {NExpends, max(1, UpLev)};
        true -> {Expends, max(1, UpLev)};
        _ ->
            get_partner_lev_p_expend({Coin, Exp, NExpendCoin, NExpendExp}, Lev + 1, MaxLev, LimitLevUp, NExpends, UpLev + 1)
    end.

%% @doc 判断是否有英雄id在上阵中
-spec check_formation_id(#role{}, list()) -> true | false.
check_formation_id(Role, Ids) ->
    FormationIds = formation_lib:list_partners(Role),
    case [IdT || IdT <- Ids, lists:member(IdT, FormationIds)] of
        [_|_] ->
            {false, ?T("有英雄在上阵中")};
        _ ->
            #formation_sys{pos_info = PosInfo} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_ARENA),
            ArenaIds = [ParId|| #formation_pos{id = ParId}<- PosInfo],
            case [IdT || IdT <- Ids, lists:member(IdT, ArenaIds)] of
                [_|_] ->
                    {false, ?T("有英雄在竞技场防御阵中")};
                _ ->
                    ArenaEliteIds = arena_elite_lib:get_formation_ids(Role),
                    case [IdT || IdT <- Ids, lists:member(IdT, ArenaEliteIds)] of
                        [_|_] ->
                            {false, ?T("有英雄在精英段位赛防御阵中")};
                        _ ->
                            ArenaClusterIds = arena_cluster:get_formation_ids(Role),
                            case [IdT || IdT <- Ids, lists:member(IdT, ArenaClusterIds)] of
                                [_|_] ->
                                    {false, ?T("有英雄在跨服竞技场防守阵容中")};
                                _ ->
                                    ResonateIds = cystal_resonate:get_ids(Role),
                                    case [IdT || IdT <- Ids, lists:member(IdT, ResonateIds)] of
                                        [_|_] ->
                                            {false, ?T("有英雄在原力水晶槽位中")};
                                        _ ->
                                            ArenaTeamIds = arena_team_member:get_formation_ids(Role),
                                            case [IdT || IdT <- Ids, lists:member(IdT, ArenaTeamIds)] of
                                                [_|_] ->
                                                    {false, ?T("有英雄在组队竞技场防御阵中")};
                                                _ ->
                                                    ArenaPeakIds = arena_peak_champion:get_formation_ids(Role),
                                                    case [IdT || IdT <- Ids, lists:member(IdT, ArenaPeakIds)] of
                                                        [_|_] ->
                                                            {false, ?T("有英雄在巅峰冠军赛防御阵中")};
                                                        _ ->
                                                            true
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% 下一阶属性
-spec next_attr(#role{}, pos_integer()) -> #attr{}.
next_attr(Role, PartnerId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        P = #partner{break_lev = BreakLev} ->
            MaxBreakLev = partner_lib:get_partner_break_max_lev(P),
            case BreakLev >= MaxBreakLev of
                true ->
                    #attr{};
                _ ->
                    #partner{base_attr = BaseAttr} = partner_lib:calc_attr(Role, P#partner{break_lev = BreakLev+1}),
                    BaseAttr
            end;
        _ ->
            #attr{}
    end.

%% 进阶
-spec partner_break(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
partner_break(Role, PartnerId) ->
    case check_can_break(Role, PartnerId) of
        {ok, P = #partner{bid = PartnerBid, break_lev = Lev}, Expend} ->
            Loss = format:val_to_loss(Expend, partner_lev_up),
            case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                {ok, NRole, _} ->
                    NewPartner = P#partner{break_lev = Lev + 1},
                    NewRole1 = do_ref_partner(NRole, NewPartner),
                    NewRole2 = cystal_resonate:fire(NewRole1),
                    NewRole = role_trigger:fire([#evt_partner{}, #evt_partner_advance{}], NewRole2),
                    log:log_gain(Loss, Role, NewRole, ?log_partner_break, util:fbin("英雄进阶, id:~w, bid:~w, lev:~w", [PartnerId, PartnerBid, Lev])),
                    log:save(partner, {NewRole, P, NewPartner, ?T("突破"), util:fbin("~w级", [Lev])}),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end;
        {false, Msg} ->
            {false, Msg}
    end.
check_can_break(Role, PartnerId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        #partner{end_time = EndTime} when EndTime =/= 0 ->
            {false, ?T("赋能英雄无法进阶")};
        #partner{resonate_lev = ResLev} when ResLev =/= 0 ->
            {false, ?T("共鸣英雄不能突破")};
        P = #partner{type = Type, bid = Bid, star = Star, break_lev = Lev}->
            MaxBreakLev = partner_lib:get_partner_break_max_lev(P),
            case Lev >= MaxBreakLev of
                true -> {false, ?T("已达突破上限")};
                _ ->
                    case check_max_lev(P) of
                        true ->
                            #partner_base_data{break_id = BreakId} = partner_data:get_base(Bid),
                            case partner_data:get_break_limit({Type, BreakId, Lev + 1}) of
                                [{star, NeedStar}] when NeedStar > Star ->
                                    {false, ?T("星级不足")};
                                _ ->
                                    case partner_data:get_break_expend({Type, BreakId, Lev}) of
                                        Expend = [_|_] ->
                                            {ok, P, Expend};
                                        _ ->
                                            {false, ?T("参数错误")}
                                    end
                            end;
                        _ ->
                            {false, ?T("满级才能进阶")}
                    end
            end;
        _ ->
            {false, ?T("找不到该英雄")}
    end.

%% @doc 升星
-spec partner_star(#role{}, pos_integer(), list(), list(), list()) -> {false, binary()} | {ok, #role{}}.
partner_star(Role, PartnerId, Add1, Add2, ItemExpend) ->
    case check_ids(Role, PartnerId, Add1, Add2) of
        {ok, P = #partner{star = Star, bid = Bid}, AddP1, AddP2, OtherList, AddLists, AddItems} ->
            case partner_data:get_star_expend({Bid, Star + 1}) of
                {_, Expend1, Expend2} when Expend1 =/= [] orelse Expend2 =/= [] ->
                    case get_items(ItemExpend, []) of
                        {ok, ItemsPartner} ->
                            case check_expend(AddP1, AddP2, Expend1, Expend2, ItemsPartner) of
                                {false, Msg} ->
                                    {false, Msg};
                                _ ->
                                    OtherExpend = partner_data:get_star_other_expend({Bid, Star + 1}),
                                    Loss = format:val_to_loss(OtherExpend ++ ItemExpend, partner_star),
                                    Gain = format:val_to_gain(AddLists ++ AddItems, partner_star),
                                    case role_gain:do_notice(Role, Loss ++ Gain, #gain_loss_opts{need_notify_fail_item = true}) of
                                        {ok, NRole} ->
                                            PartnerIds = [{BidT, LevT, StarT, BreakT}||#partner{bid = BidT, star = StarT, lev = LevT, break_lev = BreakT}<- AddP1 ++ AddP2],
                                            log:save(partner_star, {Role, util:fbin(?T("英雄bid:~w, 伙伴ID:~w, 星级:~w, 消耗伙伴id:~w"), [Bid, PartnerId, Star, PartnerIds])}),
                                            log:log_gain(Loss ++ Gain, Role, NRole, ?log_partner_star, util:fbin(?T("英雄bid:~w, 伙伴ID:~w, 星级:~w, 消耗伙伴id:~w"), [Bid, PartnerId, Star, PartnerIds])),
                                            do_partner_star(NRole, P, OtherList, PartnerId, Add1 ++ Add2);
                                        {false, #loss{msg = Msg}} ->
                                            {false, Msg};
                                        {false, #gain{msg = Msg}} ->
                                            {false, Msg}
                                    end
                            end;
                        {false, Msg} ->
                            {false, Msg};
                        _ ->
                            {false, ?T("参数错误，无法升星")}
                    end;
                _ ->
                    {false, ?T("参数错误, 该英雄不能升星")}
            end;
        {false, Msg} ->
            {false, Msg}
    end.
do_partner_star(Role = #role{partner_bag = PB}, P = #partner{bid = PartnerBid, star = Star, camp_type = CampType}, OtherList, PartnerId, Add) ->
    NewP = partner_lib:calc_attr(Role, P#partner{star = Star + 1}),
    Newlist = lists:keystore(PartnerId, #partner.id, OtherList, NewP),
    NewPB = PB#partner_bag{partner_list = Newlist, partner_had = add_partner_had(PB#partner_bag.partner_had, PartnerBid, Star + 1)},
    NewRole0 = Role#role{partner_bag = NewPB},
    push_ref_partner(NewRole0, NewP),
    NewRole1 = partner_lib:ref_formation_attr(NewRole0, PartnerId),
    NewStar = Star + 1,
    NewRole2 = role_looks:activate(NewRole1, PartnerBid, NewStar),
    NewRole3 = resonate_lib:do_fire_calc(NewRole2, PartnerId),
    NewRole4 = case NewStar =:= 5 of
                   true ->
                       role_weekly:fire(NewRole3, {add_partner, [PartnerBid]});
                   _ ->
                       NewRole3
               end,
    NewRole5 = cystal_resonate:fire_cystal_max_lev(NewRole4),
    NewRole6 = cystal_resonate:fire(NewRole5),
    NewRole8 = case (Star + 1) >= 6 of
                   true ->
                       NewRole7 = var:set_var(NewRole6, other, ?var_other_upstar_count, var:get_var(NewRole6, other, ?var_other_upstar_count, 0) + 1),
                       gift_trigger:fire(NewRole7, hero_upstar_every, []);
                   _ ->
                       NewRole6
               end,
    NewRole = role_trigger:fire([#evt_partner{ext = #{star => NewStar, camp_type => CampType}}, #evt_partner_star_up{bid = PartnerBid, star = NewStar}, #evt_partner_star{star = NewStar},
        #evt_partner_add_new{star = NewStar}, #r_evt_hero_compose{cache = #{bid => PartnerBid, star => NewStar}}, #r_evt_partner_get{cache = #{bid => PartnerBid, star => NewStar}},
        #evt_add_new_partner_bi_bid{bid = PartnerBid, star = NewStar}], NewRole8),
    do_msg(NewRole, NewP),
    sys_conn:pack_send(11006, {Add}),
    log:save(partner, {NewRole, P, NewP, ?T("升星"), util:fbin("~w星", [NewStar])}),
    {ok, NewRole}.

check_ids(Role = #role{partner_bag = #partner_bag{partner_list = List}}, PartnerId, Add1, Add2) ->
    case get_partners(List, Add1, []) of
        {false, Msg} ->
            {false, Msg};
        {ok, NewAdd1, List1} ->
            case get_partners(List1, Add2, []) of
                {false, Msg} ->
                    {false, Msg};
                {ok, NewAdd2, List2} ->
                    case check_ids_lock(Role, PartnerId, Add1, Add2) of
                        {false, Msg} ->
                            {false, Msg};
                        _ ->
                            case check_formation_id(Role, Add1 ++ Add2) of
                                {false, Msg} ->
                                    {false, Msg};
                                _ ->
                                    case lists:keyfind(PartnerId, #partner.id, List2) of
                                        #partner{end_time = EndTime} when EndTime =/= 0 ->
                                            {false, ?T("赋能英雄不能升星")};
                                        P = #partner{star = Star, bid = Bid} ->
                                            MaxStar = max_star(Bid),
                                            case MaxStar =< Star of
                                                true ->
                                                    {false, ?T("英雄已满星")};
                                                _ ->
                                                    case check_star_limit(Role, Star + 1) of
                                                        {false, Msg} ->
                                                            {false, Msg};
                                                        _ ->
                                                            {ok, AddLists, AddItems} = partner_decompose:partner_decompose_info(Role, Add1 ++ Add2, [], []),
                                                            {ok, P, NewAdd1, NewAdd2, List2, AddLists, AddItems}
                                                    end
                                            end;
                                        _ ->
                                            {false, ?T("参数错误, 找不到英雄id")}
                                    end
                            end
                    end
            end
    end.
check_ids_lock(Role, PartnerId, Add1, Add2) ->
    case is_lock(Role, PartnerId, [?partner_lock_type_2]) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            case is_lock(Role, Add1 ++ Add2, [?partner_lock_type_1, ?partner_lock_type_2]) of
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    ok
            end
    end.

check_expend(Add1, Add2, Expend1, Expend2, ItemExpend) ->
    case check_expend1(Add1, Expend1) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            case check_expend(Add2, Expend2, ItemExpend) of
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    ok
            end
    end.

check_expend1([], []) -> ok;
check_expend1(Add, [{Bid, Star, Num}|Expend]) ->
    L = [P || P = #partner{bid = BidT, star = StarT} <- Add, StarT == Star andalso Bid == BidT],
    case length(L) == Num of
        true ->
            check_expend1(Add -- L, Expend);
        _ ->
            {false, ?T("升星失败,消耗数量有误")}
    end;
check_expend1(Add, Expend) ->
    ?ERR("消耗数量选择过多:~w ~w", [Add, Expend]),
    {false, ?T("升星失败,消耗数量选择过多")}.

check_expend([], [], []) -> ok;
check_expend(Add, [{CampType, Star, Num}|Expend], ItemExpend) ->
    L1 = [P || P = #partner{camp_type = CampTypeT, star = StarT} <- Add, StarT == Star andalso (CampType == 0 orelse CampTypeT == CampType)],
    L2 = [T || T = {CampTypeT, StarT} <- ItemExpend, StarT == Star andalso (CampType == 0 orelse CampTypeT == CampType)],
    L = L1 ++ L2,
    case length(L) == Num of
        true ->
            check_expend(Add -- L1, Expend, ItemExpend -- L2);
        _ ->
            {false, ?T("升星失败,消耗数量有误")}
    end;
check_expend(Add, Expend, ItemExpend) ->
    ?ERR("消耗数量选择过多:~w ~w ~w", [Add, Expend, ItemExpend]),
    {false, ?T("升星失败,消耗数量选择过多")}.

get_partners(List, [], L) -> {ok, L, List};
get_partners(List, [Id | Ids], L) ->
    case lists:keytake(Id, #partner.id, List) of
        {value, #partner{end_time = EndTime}, _Other} when EndTime =/= 0 ->
            {false, ?T("赋能英雄不能作为升星材料")};
        {value, P, Other} ->
            get_partners(Other, Ids, [P|L]);
        _ ->
            {false, ?T("参数错误 找不到该英雄")}
    end.

get_items([], L) -> {ok, L};
get_items([{BaseId, Num}| Ids], L) ->
    case item_data:get(BaseId) of
        #item_base{type = ?item_type_hero_hun}->
            {CampType, Star} = item_data:get_hero_hun(BaseId),
            NewL = [{CampType, Star} || _I <- lists:seq(1, Num)],
            get_items(Ids, NewL ++ L);
        _ ->
            {false, ?T("参数错误 找不到该物品")}
    end.

max_star(Bid) ->
    lists:max(partner_data:get_stars_by_bid(Bid)).

check_star_limit(Role, 11) ->
    NeedWorldLev = partner_data:get_constant(staropen11_world_lev),
    NeedRoleLev = partner_data:get_constant(staropen11_player_lev),
    OtherLimit = partner_data:get_constant(staropen11_3rd_open_limit),
    case role_misc:check_open_cond(OtherLimit, Role) of
        {false, Msg} ->
            case role_misc:check_open_cond([NeedWorldLev], Role) of
                {false, _Msg} ->
                    case role_misc:check_open_cond([NeedRoleLev], Role) of
                        {false, Msg} ->
                            {false, Msg};
                        _ -> true
                    end;
                _ -> true
            end;
        _ -> true
    end;
check_star_limit(Role, 12) ->
    NeedWorldLev = partner_data:get_constant(staropen12_world_lev),
    NeedRoleLev = partner_data:get_constant(staropen12_player_lev),
    OtherLimit = partner_data:get_constant(staropen12_3rd_open_limit),
    case role_misc:check_open_cond(OtherLimit, Role) of
        {false, Msg} ->
            case role_misc:check_open_cond([NeedWorldLev], Role) of
                {false, _Msg} ->
                    case role_misc:check_open_cond([NeedRoleLev], Role) of
                        {false, Msg} ->
                            {false, Msg};
                        _ -> true
                    end;
                _ -> true
            end;
        _ -> true
    end;
check_star_limit(Role = #role{partner_bag = #partner_bag{partner_had = HasList}}, 13) ->
    LimitLev1 = partner_data:get_constant(staropen13_limit_lev1),
    LimitLev2 = partner_data:get_constant(staropen13_limit_lev2),
    {HadStar, HadSatrNum} = partner_data:get_constant(staropen13_limit_partner),
    OtherLimit = partner_data:get_constant(staropen13_3rd_open_limit),
    case role_misc:check_open_cond(OtherLimit, Role) of
        {false, Msg} ->
            case length([{Id, Star}|| {Id, _, _, Star} <- HasList, Star >= HadStar]) >= HadSatrNum of
                true ->
                    case role_misc:check_open_cond(LimitLev1, Role) of
                        {false, _Msg} ->
                            case role_misc:check_open_cond([LimitLev2], Role) of
                                {false, Msg} ->
                                    {false, ?T("满足以下条件开启13星：\n1.拥有过2个12星英雄\n2.个人/世界等级达到170级 或 个人等级到达180级!!")};
                                _ -> true
                            end;
                        _ -> true
                    end;
                _ ->
                    {false, ?T("满足以下条件开启13星：\n1.拥有过2个12星英雄\n2.个人/世界等级达到170级 或 个人等级到达180级!")}
%%            {false, util:fbin(?T("至少拥有过~w个~w星英雄,功能才开放"), [HadSatrNum, HadStar])}
            end;
        _ -> true
    end;
check_star_limit(_, _) -> true.

%% 伙伴升星传闻处理
%%do_msg(Role, #partner{name = Name, add_star = 5, star = 5, rare_type = RareType}) ->
%%    Msg = color:msg(?T("吉运当头，冒险家~ts成功召唤出~ts星橙色史诗英雄~ts！"), [{role, Role#role.name}, {red, 5}, {partner, {RareType, Name}}]),
%%    notice:broadcast(rumor, Msg);
%%do_msg(Role, #partner{name = Name, star = 5, rare_type = RareType}) ->
%%    Msg = color:msg(?T("天地色变，冒险家~ts获得~ts星英雄~ts，实力暴涨！"), [{role, Role#role.name}, {red, 5}, {partner, {RareType, Name}}]),
%%    notice:broadcast(rumor, Msg);
do_msg(Role, #partner{name = Name, star = 6}) ->
    Msg = color:msg(?T("天啦噜，冒险家~ts成功合成出~ts星英雄~ts，实力突飞猛进！"), [{role, Role#role.name}, {red, 6}, {red, Name}]),
    notice:broadcast(rumor_left_top, Msg);
do_msg(Role, #partner{name = Name, star = Star}) when Star > 6 andalso Star < 10 ->
    Msg = color:msg(?T("小伙伴们都惊呆了，冒险家~ts成功将英雄~ts提升至~ts星，实力暴涨！"), [{role, Role#role.name}, {red, Name}, {red, Star}]),
    notice:broadcast(rumor_left_top, Msg);
do_msg(Role, #partner{name = Name, star = 10}) ->
    Msg = color:msg(?T("惊天动地，冒险家~ts成功将英雄~ts升至~ts星，走上人生巅峰！"), [{role, Role#role.name}, {red, Name}, {red, 10}]),
    notice:broadcast(rumor_left_top, Msg);
do_msg(Role, #partner{name = Name, star = Star}) when Star > 10 ->
    Msg = color:msg(?T("冒险家~ts成功将英雄~ts提升至~ts星，神之光辉再临冒险大陆！"), [{role, Role#role.name}, {red, Name}, {red, Star}]),
    notice:broadcast(rumor_left_top, Msg);
do_msg(_Role, _) ->
    ok.

%% 获取英雄最大等级
get_max_lev(P = #partner{bid = Bid, break_lev = BreakLev, star = Star}) ->
    #partner_base_data{type = Type, break_id = BreakId} = partner_data:get_base(Bid),
    MaxBreak = partner_lib:get_partner_break_max_lev(P),
    case BreakLev >= MaxBreak of
        false ->
            partner_data:get_break_max_lev({Type, BreakId, BreakLev});
        _ ->
            partner_data:get_star_max_lev({Bid, Star})
    end.

%% 判断英雄等级是否是当前等级上限
check_max_lev(P = #partner{lev = Lev})->
    MaxLev = get_max_lev(P),
    Lev >= MaxLev.

%% 判断是否已拥有该英雄
has_partner_by_bid(#role{partner_bag = #partner_bag{partner_list = PartnerList}}, Id) ->
    case lists:keyfind(Id, #partner.bid, PartnerList) of
        false -> false;
        _ -> true
    end.

%% @doc 英雄合成
-spec partner_compound(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}, list()} | {false, binary()}.
partner_compound(Role, Bid, Num) ->
    case partner_data:get_compound_info(Bid) of
        {ExpendNum, RandId} ->
            Expend = [{Bid, ExpendNum * Num}],
            Loss = format:val_to_loss(Expend, partner_compound),
            case role_gain:do(Role, Loss) of
                {ok, NRole} ->
                    RandList = partner_data:get_rand_list(RandId),
                    case do_partner_compound(NRole, RandList, Num, []) of
                        {false, Msg} ->
                            {false, Msg};
                        {NewRole, AddPartnerId} ->
                            log:log_gain(Loss, Role, NRole, ?log_partner_compound, util:fbin(?T("英雄合成，消耗:~w 获得:~w"), [Expend, AddPartnerId])),
                            {ok, NewRole, AddPartnerId}
                    end;
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("参数错误, 找不到合成信息")}
    end.

do_partner_compound(Role, _RandList, Num, L) when Num =< 0 ->
    {Role,  L};
do_partner_compound(Role, RandList, Num, L) ->
    {PartnerId, _} = util:rand_list(RandList, 2),
    case add_partners(Role, PartnerId, partner_compose) of
        {false, Msg} -> {false, Msg};
        NRole ->
            do_partner_compound(NRole, RandList, Num - 1, [PartnerId|L])
    end.

%% 英雄转换
-spec convert_partner(#role{}, #partner{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
convert_partner(Role = #role{item_next_id = NextId, partner_bag = PB = #partner_bag{partner_had = HasPartners, partner_list = List}},
        OldP = #partner{id = Id, bid = OldBid, star = InitStar, lev = InitLev, eqm = Eqm, artifacts = Artifacts, break_lev = BreakLev, holy_eqm = HolyEqm}, NewBid) ->
    case partner_data:get_base(NewBid) of
        BaseData = #partner_base_data{} ->
            NewPartnerT = #partner{} = init_partner(Role, BaseData, NextId, InitLev, InitStar),
            NewPartner1 = NewPartnerT#partner{eqm = Eqm, artifacts = Artifacts, break_lev = BreakLev, holy_eqm = HolyEqm},
            NewPartner = partner_lib:calc_attr(Role, NewPartner1),
            NewPartnerList = [NewPartner | List],
            NewList = lists:keydelete(Id, #partner.id, NewPartnerList),
            Role1 = Role#role{item_next_id = NextId + 1, partner_bag = PB#partner_bag{partner_had = add_partner_had(HasPartners, NewBid, InitStar), partner_list = NewList}},
            FireRole = role_trigger:fire([#evt_partner{}, #evt_add_new_partner_bi_bid{bid = NewBid, star = InitStar}], Role1),
            NRole = role_looks:activate(FireRole, NewBid, InitStar),
            push_new_partner(NRole, [NewPartner]),
            sys_conn:pack_send(11006, {[Id]}),
                catch log:save(partner, {Role, OldP, NewPartner, ?T("英雄置换"), util:fbin("原Id：~w，原Bid:~w, 新Id：~w", [Id, OldBid, NextId])}),
            {ok, NRole};
        {false, Msg} ->
            ?ERR("转换伙伴ERR ~w, ~w级, ~w, Msg ~w",[Role#role.id, InitLev, NewBid, Msg]),
            {false, Msg}
    end.

%% 活动置换
-spec holiday_convert_partner(#role{}, #partner{}, pos_integer(), list(), list()) ->{false, bitstring()} | {ok, #role{}}.
holiday_convert_partner(Role = #role{item_next_id = NextId, partner_bag = PB},
        OldP = #partner{id = PartnerId, bid = SrcBid, star = InitStar, lev = InitLev, eqm = Eqm, artifacts = Artifacts, break_lev = BreakLev, holy_eqm = HolyEqm, dower_skill = DowerSkill}, TargetBid, RestPartnerList, Ids) ->
    case partner_data:get_base(TargetBid) of
        BaseData = #partner_base_data{} ->
            case lists:member(InitStar, partner_data:get_stars_by_bid(TargetBid)) of
                true ->
                    NewPartnerT = #partner{} = partner:init_partner(Role, BaseData, NextId, InitLev, InitStar),
                    NewPartner1 = NewPartnerT#partner{eqm = Eqm, artifacts = Artifacts, break_lev = BreakLev, holy_eqm = HolyEqm, dower_skill = DowerSkill},
                    NewPartner = partner_lib:calc_attr(Role, NewPartner1),
                    NewPartnerList = [NewPartner | RestPartnerList],
                    NewPB = PB#partner_bag{partner_list = NewPartnerList, partner_had = add_partner_had(PB#partner_bag.partner_had, TargetBid, InitStar)},
                    NewRole0 = Role#role{item_next_id = NextId + 1, partner_bag = NewPB},
                    NewRole1 = role_looks:activate(NewRole0, TargetBid, InitStar),
                    NewRole = role_trigger:fire([#evt_partner{}, #evt_partner_star_up_specific{bid = TargetBid, star = InitStar},
                        #evt_add_new_partner_bi_bid{bid = TargetBid, star = InitStar}], NewRole1),
                    push_new_partner(NewRole, [NewPartner]),
                    sys_conn:pack_send(11006, {[PartnerId|Ids]}),
                    log:save(partner, {NewRole, OldP, NewPartner, ?T("活动置换"), util:fbin("原Id:~w, 原Bid:~w, 新Id:~w, 新Bid:~w, 星级:~w", [PartnerId, SrcBid, NextId + 1, TargetBid, InitStar])}),
                    {ok, NewRole};
                _ ->
                    ?ERR("~ts英雄尝试使用伙伴Id:~w转换 Bid:~w 星级:~w 不存在的英雄", [Role#role.name, PartnerId, TargetBid, InitStar]),
                    {false, ?T("转换的英雄不存在该星级")}
            end;
        _ ->
            ?ERR("~ts英雄尝试使用伙伴Id:~w转换 Bid:~w 不存在的英雄", [Role#role.name, PartnerId, TargetBid]),
            {false, ?T("转换的英雄不存在")}
    end.

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%% 
%%                          英雄消息推送
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% 推送全部英雄
push_all_partner(Role = #role{partner_bag = #partner_bag{type = Type, partner_list = List, num = Num, buy_num = BuyNum}}) ->
    NewNum = Num + get_bag_num(Role),
    PushList = [to_partner_info_p(P)||P<-List],
    sys_conn:pack_send(11000, {Type, NewNum, BuyNum, PushList}).

push_all_partner2(Role = #role{partner_bag = #partner_bag{type = Type, partner_list = List, num = Num, buy_num = BuyNum}}) ->
    NewNum = Num + get_bag_num(Role),
    PushList = [to_partner_base_p(P)||P<-List],
    sys_conn:pack_send(11025, {Type, NewNum, BuyNum, PushList}).

push_all_partner_list(Role = #role{partner_bag = #partner_bag{type = Type, num = Num, buy_num = BuyNum}}, List) ->
    NewNum = Num + get_bag_num(Role),
    PushList = [to_partner_base_p(P)||P<-List],
    sys_conn:pack_send(11025, {Type, NewNum, BuyNum, PushList}).

push_all_partner_attr(#role{partner_bag = #partner_bag{partner_list = AllList}}, Ids) ->
    List = [P || P = #partner{id = Id} <- AllList, lists:member(Id, Ids)],
    PushList = [to_partner_attr_info_p(P)||P<-List],
    sys_conn:pack_send(11026, {PushList}).

%% 获得新英雄
push_new_partner(_Role, Partners) ->
    PushList = [to_partner_info_p(P)||P<-Partners],
    sys_conn:pack_send(11001, {PushList}).
%% 单个英雄属性变化通知
push_ref_partner(_Role, Partner) ->
    sys_conn:pack_send(11002, to_partner_ref_info(Partner)).

%% 单个英雄属性变化通知
push_ref_new_partner(_Role, Partners) ->
    PushList = [to_partner_info_p(P)||P<-Partners],
    sys_conn:pack_send(11073, {PushList}).

%% 英雄属性变化通知
push_ref_partners(_Role, RefPartners) ->
    PushList = [{Id, Power, AllAttr}||#partner{id = Id, power = Power, all_attr = AllAttr}<- RefPartners],
    sys_conn:pack_send(11007, {PushList}).

%% 英雄背包容量情况
push_partner_bag(Role = #role{partner_bag =  #partner_bag{buy_num = BuyNum, num = Num}}) ->
    NewNum = Num + get_bag_num(Role),
    sys_conn:pack_send(11009, {?true, ?T(""), NewNum, BuyNum}).

%% 转换为英雄协议数据
to_partner_attr_info_p(#partner{id = Id, all_attr = AllAttr, eqm = Eqm, artifacts = Artifacts}) ->
    PushEqm = [to_push_item(E)||E<-Eqm],
    CliArtifacts = [{Pos, to_push_item(Items)}||{Pos, Items = #item{}}<-Artifacts],
    {Id, AllAttr, PushEqm, CliArtifacts}.
to_partner_info_p(Partner = #partner{all_attr = AllAttr, group_attr = GroupAttr, eqm = Eqm, artifacts = Artifacts, dower_skill = Skills}) ->
    PushEqm = [to_push_item(E)||E<-Eqm],
    CliArtifacts = [{Pos, to_push_item(Items)}||{Pos, Items = #item{}}<-Artifacts],
    {to_partner_base_p(Partner), AllAttr, to_cli_group(GroupAttr), PushEqm, CliArtifacts, Skills}.
to_partner_info_share_p(Partner = #partner{all_attr = AllAttr, group_attr = GroupAttr, eqm = Eqm, artifacts = Artifacts, dower_skill = DowerSkill, holy_eqm = HolyEqm}) ->
    PushEqm = [to_push_item(E)||E<-Eqm],
    CliArtifacts = [{Pos, to_push_item(Items)}||{Pos, Items = #item{}}<-Artifacts],
    CliHolyEqm = [to_push_item(Items) || Items <- HolyEqm],
    {to_partner_base_p(Partner), AllAttr, to_cli_group(GroupAttr), PushEqm, CliArtifacts, DowerSkill, CliHolyEqm}.
to_push_item(I = #item{main_attr = MainAttr, attr = Attr, extra_attr = ExtraAttr, holy_eqm_attr = HolyEqmAttr}) ->
    PushMainAttr = [{attr_data:attr_atom2id(K), V}||{K, V}<-MainAttr],
    PushAttr = [{attr_data:attr_atom2id(K), util:uceil(V*1000)}||{K, V}<-Attr],
    CliExtraAttr = [{attr_data:attr_atom2id(AttrType), util:uceil(Val*1000)} || {AttrType, Val} <- ExtraAttr],
    CliHolyEqmAttr = [{Pos, attr_data:attr_atom2id(K), util:uceil(V)} || {Pos, K, V} <- HolyEqmAttr, Pos < 100],
    I#item{main_attr = PushMainAttr, attr = PushAttr, extra_attr = CliExtraAttr, holy_eqm_attr = CliHolyEqmAttr}.

to_partner_ref_info(Partner = #partner{all_attr = AllAttr, group_attr = GroupAttr}) ->
    {to_partner_base_p(Partner), AllAttr, to_cli_group(GroupAttr)}.

to_cli_group(GroupAttr = #group_attr{atk = Atk, hp_max = HpMax, def = Def, speed = Speed}) ->
    GroupAttr#group_attr{
        atk = util:ceil(Atk*1000)
        ,hp_max = util:ceil(HpMax*1000)
        ,def = util:ceil(Def*1000)
        ,speed = util:ceil(Speed*1000)
    }.

%% #partner{}转换为#partner_base_p{}
to_partner_base_p(P) ->
    #partner_base_p{
        partner_id = P#partner.id
        ,bid = P#partner.bid
        ,lev = P#partner.lev
        ,star = P#partner.star
        ,star_step = P#partner.star_step
        ,quality = P#partner.quality
        ,break_lev = P#partner.break_lev
        ,power = P#partner.power
        ,skills = P#partner.skills
        ,add_star = P#partner.add_star
        ,is_lock = P#partner.is_lock
        ,use_skin = P#partner.use_skin
        ,end_time = P#partner.end_time
        ,resonate_lev = P#partner.resonate_lev
        ,resonate_break_lev = P#partner.resonate_break_lev
    }.

%% 获取VIP加成的英雄背包
-spec get_bag_num(#role{}) -> pos_integer().
get_bag_num(Role) ->
    case vip:get_effect(Role, normal) of
        L = [_|_] ->
            list_util:keyfind(baglimit, L, 0);
        _ -> 0
    end.

%% 设置英雄过期校验定时器
-spec set_overdue_timer(#role{}) -> #role{}.
set_overdue_timer(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}}) ->
    Now = date:unixtime(),
    RestTime = [EndTime - Now || #partner{end_time = EndTime} <- PartnerList, EndTime > 0],
    case RestTime of
        [] ->
            Role;
        TL ->
            T = max(5, lists:min(TL)),
            role_timer:set(#timer{id = partner_resonate_check_timer, timeout = T * 1000, m = ?MODULE, f = overdue, a = []}, Role)
    end.
%% 英雄过期
-spec overdue(#role{}) -> {ok, #role{}}.
overdue(Role = #role{partner_bag = PB = #partner_bag{partner_list = PartnerList}}) ->
    {NewPartnerList, BidList, ItemList, Logs} = overdue(PartnerList, [], date:unixtime(), [], [], []),
    Gain = format:val_to_gain(BidList ++ ItemList, partner_decompose),
    case role_gain:do_mail_and_notice(Role, Gain, ?T("赋能英雄失效返还补发"), ?T("尊敬的玩家，您的赋能英雄过期时背包已满。以下是英雄身上穿戴的装备、符文和神装，请查收"), ?LS("赋能英雄过期")) of
        {ok, Role1, _} ->
            log:log_gain(Gain, Role, Role1, ?LS("赋能英雄过期"), util:fbin("过期英雄信息:~w ", [Logs])),
            Role2 = Role1#role{partner_bag = PB#partner_bag{partner_list = NewPartnerList}},
            Role3 = set_overdue_timer(Role2),
            NRole = overdue_mail(Logs, Role3),
            {ok, NRole};
        _ERR ->
            ?ERR("~ts在处理过期英雄时发生意外 ~w", [Role#role.name, _ERR]),
            NRole = set_overdue_timer(Role),
            {ok, NRole}
    end.
overdue([], PartnerList, _Now, BidList, ItemsList, Logs) ->
    {PartnerList, BidList, ItemsList, Logs};
overdue([#partner{id = Id, bid = Bid, star = Star, lev = Lev, break_lev = BreakLev, end_time = EndTime, artifacts = Artifacts, holy_eqm = HolyEqm, eqm = EqmsT} | Other],
        PartnerList, Now, BidList, ItemsList, Logs) when EndTime =/= 0 andalso Now >= EndTime ->  %% 暂时只有符文，神装和装备返还
    Eqms = [{BId, 1}|| #item{base_id = BId} <- EqmsT],
    Artifact = [Data||{_, Data}<- Artifacts],
    NewLogs = [{Id, Bid, Star, Lev, BreakLev, EndTime} | Logs],
    sys_conn:pack_send(11006, {[Id]}),
    overdue(Other, PartnerList, Now, Eqms ++ BidList, HolyEqm ++ Artifact ++ ItemsList, NewLogs);
overdue([P | Other], PartnerList, Now, BidList, ItemsList, Logs) ->
    overdue(Other, [P | PartnerList], Now, BidList, ItemsList, Logs).

overdue_mail([], Role) ->
    Role;
overdue_mail([{_Id, Bid, Star, _Lev, _BreakLev, EndTime} | L], Role) ->
    StartTime = EndTime - ?minu_s(resonate_data:get_const(empowerment_span)),
    {{Y, M, D}, {HH0, MM0, SS0}} = date:seconds_to_datetime(StartTime),
    HH = util:if_true(HH0 < 10, util:fbin("0~w", [HH0]), integer_to_binary(HH0)),
    MM = util:if_true(MM0 < 10, util:fbin("0~w", [MM0]), integer_to_binary(MM0)),
    SS = util:if_true(SS0 < 10, util:fbin("0~w", [SS0]), integer_to_binary(SS0)),
    #partner_base_data{name = Name} = partner_data:get_base(Bid),
    {ok, RoleT} = mail:add(Role, {?T("赋能英雄失效"), util:fbin("尊敬的冒险者，您在~w年~w月~w日~ts:~ts:~ts中赋能的英雄~ts已失效并消失，该英雄身上所有装备、神装、符文也会在失效后返还且存放到您的背包当中，请留意。", [Y, M, D, HH, MM, SS, color:string(red, util:fbin(?T("【~w星~ts】"), [Star, Name]))]), [], [], ?T("赋能英雄"), ?day_s(7) + date:unixtime()}),
    overdue_mail(L, RoleT);
overdue_mail([_ | L], Role) ->
    overdue_mail(L, Role).
