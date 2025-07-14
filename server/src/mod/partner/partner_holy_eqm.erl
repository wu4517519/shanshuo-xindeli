%%----------------------------------------------------
%% 神装首饰
%%
%% @author yzq
%%----------------------------------------------------
-module(partner_holy_eqm).
-export([
    init/1
    ,get_set_skill/1
    ,info/2
    ,push_partner_holy_eqm/1
    ,dress_holy_eqm/3
    ,drop_holy_eqm/3
    ,holy_eqm_ref/4
    ,holy_eqm_ref_save/3
    ,holy_eqm_sell/2
    ,holy_eqm_sell_info/2
    ,show_holy_eqm_attr/2
    ,fire/2
    ,fire/3
    ,login/1
]).
-include("common.hrl").
-include("role.hrl").
-include("item.hrl").
-include("holy_eqm.hrl").
-include("partner.hrl").
-include("log.hrl").
-include("gain.hrl").
-include("assets.hrl").
-include("trigger.hrl").
-include("var.hrl").

%% 初始化神装属性
-spec init(#item{}) -> #item{}.
init(Item = #item{base_id =  Bid}) ->
    case is_holy_eqm(Item) of
        false -> Item;
        _ ->
            case partner_holy_eqm_data:get_rand_attr_group(Bid) of
                {0, _} -> Item;
                {_, 0} -> Item;
                {Num, GroupId} ->
                    AttrMaxL = partner_holy_eqm_data:get_group_max(GroupId),
                    RandList = partner_holy_eqm_data:attr_rand_list(GroupId),
                    NItem = do_init_attr(Num, RandList, AttrMaxL, Item),
                    NItem;
                _ -> Item
            end
    end.

do_init_attr(_, [], _, Item) ->
    Item;
do_init_attr(Num, _, _, Item) when Num =< 0->
    Item;
do_init_attr(Num, RandList, AttrMaxL, Item = #item{holy_eqm_attr = HolyEqmAttr, data = ExtraData}) ->
    RandData = util:rand_list(RandList, #holy_eqm_attr_data.first_pro),
    Attr = RandData#holy_eqm_attr_data.attr,
    TimeMin = RandData#holy_eqm_attr_data.time_min,
    {MinVal, MaxVal} = RandData#holy_eqm_attr_data.val_range,
    Val = util:rand(MinVal, MaxVal),
    {NewVal, NewRandList} = case lists:keyfind(Attr, 1, AttrMaxL) of
        {_, ValMax, IsRepeat} ->
            NewValT = util:if_true(Val > ValMax, ValMax, Val),
            NewRandListT = case IsRepeat =:= ?false of
                              true -> [D || D = #holy_eqm_attr_data{attr = AttrT} <- RandList, AttrT =/= Attr];
                              _ -> RandList
                          end,
            {NewValT, NewRandListT};
        _ ->
            {Val, RandList}
    end,
    NewHolyEqmAttr = lists:keystore(Num, 1, HolyEqmAttr, {Num, Attr, NewVal}),
    PosL = list_util:keyfind(?item_data_extra_holy_eqm_ref_time, ExtraData, []),
    NewPosL = lists:keystore(Num, 1, PosL, {Num, TimeMin}),
    NewExtraData = lists:keystore(?item_data_extra_holy_eqm_ref_time, 1, ExtraData, {?item_data_extra_holy_eqm_ref_time, NewPosL}),
    NewItem = Item#item{holy_eqm_attr = NewHolyEqmAttr, data = NewExtraData},
    do_init_attr(Num - 1, NewRandList, AttrMaxL, NewItem).

%% @doc 套装属性
-spec get_set_skill(#partner{}) -> {list(), list()}.
get_set_skill(#partner{holy_eqm = HolyEqm}) ->
    get_set_skill(lists:keysort(#item.set_id, HolyEqm), [], []).
get_set_skill([], AttrL, SkillL) -> {AttrL, SkillL};
get_set_skill(HolyEqm = [#item{set_id = SetId} | _], AttrL, SkillL) ->
%%    SetBid = SetId div 100,
%%    L1 = [I || I = #item{set_id = SetT}<- HolyEqm, SetT >= SetId andalso ((SetT div 100) == SetBid)],
%%    L2 = HolyEqm -- [I || I = #item{set_id = SetT}<- HolyEqm, SetT == SetId],
%%    Num = length(L1),
%%    AllSkill = partner_holy_eqm_data:get_eqm_set_skill({SetId, Num}),

    SetBid = SetId div 100,
    %% 1,计算出同套装的所有装备
    L1 = [I || I = #item{set_id = SetT}<- HolyEqm, ((SetT div 100) == SetBid)],
    %% 2,从高星开始计算出套装属性，并记录已计算的套装数量，如果当前套装数量小于已计算的套装数量 则不额外计算属性
    Fun1 = fun(#item{set_id = SetT}, {AccSkills, CalcNum}) ->
        Temp = [I || I = #item{set_id = SetTemp}<- L1, SetTemp >= SetT andalso ((SetTemp div 100) == SetBid)],
        NumT = length(Temp),
        case NumT > CalcNum of
            true ->
                AddSkills = partner_holy_eqm_data:get_eqm_set_skill({SetT, NumT}),
                DelSkills = partner_holy_eqm_data:get_eqm_set_skill({SetT, CalcNum}),
                Fun2 = fun(SkillId, SkillAccT) when is_integer(SkillId) ->  %% 技能ID
                    SkillAccT;
                    ({AttrName, DelVal}, SkillAccT) ->   %% 加成属性
                        AddAttrListT = [{AttrNameT, AddVal} || {AttrNameT, AddVal} <- AddSkills, AttrNameT == AttrName],
                        AddVal2 = lists:sum([AddVal || {AttrNameT, AddVal} <- AddAttrListT]),
                        AddSkillsT = AddSkills -- AddAttrListT,
                        [{AttrName, max(0, AddVal2 - DelVal)} | AddSkillsT]
                      end,
                SkillsT = lists:foldl(Fun2, AddSkills, DelSkills),
                {SkillsT ++ AccSkills, NumT};
            _ ->
                {AccSkills, CalcNum}
        end
    end,
    {AllSkill, _} = lists:foldl(Fun1, {[], 0}, lists:reverse(lists:keysort(#item.set_id, L1))),
%%    Num = length(L1),
%%    AllSkill = partner_holy_eqm_data:get_eqm_set_skill({SetId, Num}),
    %% 3,当前套装属性已计算 移除
    L2 = HolyEqm -- L1,
    %% 4,当前套装属性累加进统计数据
    Fun = fun(SkillId, {AttrAcc, SkillAcc}) when is_integer(SkillId) ->  %% 技能ID
        {AttrAcc, [SkillId | SkillAcc]};
        (Attr = {_, _}, {AttrAcc, SkillAcc}) ->   %% 加成属性
            {item_lib:merge([Attr], AttrAcc), SkillAcc}
          end,
    {NewAttrL, NewSkillL} = lists:foldl(Fun, {AttrL, SkillL}, AllSkill),
    get_set_skill(L2, NewAttrL, NewSkillL).

%% @doc 请求神装数据
-spec info(#role{}, list()) -> {ok, #role{}} | {false, binary()}.
info(Role, PartnerIds) ->
    info(Role, PartnerIds, []).
info(_Role, [], L) -> L;
info(Role, [PartnerId | PartnerIds], L) ->
    case partner_lib:get_partner(Role, PartnerId) of
        #partner{holy_eqm = HolyEqm} ->
            info(Role, PartnerIds, [{PartnerId, [to_push_item(E)||E<-HolyEqm]} | L]);
        _ ->
            info(Role, PartnerIds, [{PartnerId, []} | L])
    end.

%% @doc 登陆
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
%%    {ok, NRole} = fire(Role, login),
    NewRole = holy_eqm_lottery:fire_open(Role, login),
    {ok, NewRole}.

%% @doc 判断是否开启神装
-spec fire(#role{}, atom()) -> {ok, #role{}} | {false, binary()}.
fire(_, Role, lev) -> %% 升级触发
    fire(Role, lev).
fire(Role = #role{lev = Lev}, lev) -> %% 升级触发
    WorldLev = world_lev:get_world_lev(),
    LimitWorldLev = drama_data:get_const(heaven_world_lev),
    MaxLimitLev = drama_data:get_const(heaven_player_lev1),
    MinLimitLev = drama_data:get_const(heaven_player_lev2),
    case var:get_var(Role, other, ?var_other_holy_eqm_first_open, ?false) of
        ?false when (Lev == MaxLimitLev andalso WorldLev < LimitWorldLev) orelse (Lev == MinLimitLev andalso WorldLev >= LimitWorldLev) ->
            NRole = var:set_var(Role, other, ?var_other_holy_eqm_first_open, ?true),
            FireRole = role_trigger:fire([#holy_eqm_frist_open{}], NRole),
            {ok, FireRole};
        _ ->
            {ok, Role}
    end;
fire(Role = #role{lev = Lev}, _) -> %% 世界等级第一次达到限制等级时 对全体在线成员执行
    case sys_env:get(holy_eqm_check, false) of
        true ->
            MaxLimitLev = drama_data:get_const(heaven_player_lev1),
            MinLimitLev = drama_data:get_const(heaven_player_lev2),
            case var:get_var(Role, other, ?var_other_holy_eqm_first_open, ?false) of
                ?false when Lev >= MinLimitLev andalso Lev < MaxLimitLev ->
                    NRole = var:set_var(Role, other, ?var_other_holy_eqm_first_open, ?true),
                    FireRole = role_trigger:fire([#holy_eqm_frist_open{}], NRole),
                    {ok, FireRole};
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 推送神装变化
-spec push_partner_holy_eqm(#partner{}) -> ok.
push_partner_holy_eqm(#partner{id = Id, power = Power, all_attr = Attr, holy_eqm = HolyEqm}) ->
    PushEqm = [to_push_item(E)||E<-HolyEqm],
    sys_conn:pack_send(11091, {Id, Power, Attr, PushEqm}),
    ok.

to_push_item(I = #item{main_attr = MainAttr, holy_eqm_attr = HolyEqmAttr}) ->
    PushMainAttr = [{attr_data:attr_atom2id(K), V}||{K, V}<-MainAttr],
    PushAttr = [{Pos, attr_data:attr_atom2id(K), util:uceil(V)}||{Pos, K, V}<-HolyEqmAttr],
    I#item{main_attr = PushMainAttr, holy_eqm_attr = PushAttr}.

%% 穿戴神装
-spec dress_holy_eqm(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
dress_holy_eqm(Role = #role{partner_bag = PB = #partner_bag{partner_list = PList}}, PartnerId, ItemId) ->
    case can_dress(Role, PartnerId, ItemId) of
        {false, Msg} ->
            {false, Msg};
        {ok, P = #partner{holy_eqm = HolyEqm, name = Name}, Item = #item{base_id = BaseId, type = Type}} ->
            OldItemL =
                case lists:keyfind(Type, #item.type, HolyEqm) of
                    false -> [];
                    OldItem -> [OldItem]
                end,
            Loss = format:val_to_loss([{ItemId, 1}], holy_eqm_dress_id),
            Gain = format:val_to_gain(OldItemL, change),
            case role_gain:do(Role, Loss ++ Gain) of
                {ok, NRole} ->
                    log:log_gain(Loss ++ Gain, Role, NRole, ?LS("神装穿戴"), util:fbin("神装穿戴, 伙伴id:~w, 道具Id:~w, 物品Id:~w", [PartnerId, ItemId, BaseId])),
                    NewHolyEqm = lists:keystore(Type, #item.type, HolyEqm, Item),
                    NewPT = P#partner{holy_eqm = NewHolyEqm},
                    NewP = partner_lib:calc_attr(NRole, NewPT),
                    NewPB = PB#partner_bag{partner_list = lists:keystore(PartnerId, #partner.id, PList, NewP)},
                    NewRole0 = NRole#role{partner_bag = NewPB},
                    NewRole = partner_lib:ref_formation_attr(NewRole0, PartnerId),
                    push_partner_holy_eqm(NewP),
                    FireRole = do_dress_fire(NewRole, NewHolyEqm, #{hero_name => Name}),
                    NewRole2 = holy_eqm_lottery:fire_open(FireRole, fire),
                    NewRole3 = cystal_resonate:fire(NewRole2),
                    {ok, NewRole3};
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end
    end.
do_dress_fire(Role, HolyEqm, _Cache) when length(HolyEqm) < 4 -> Role;
do_dress_fire(Role, HolyEqm = [#item{base_id = Bid, set_id = SetId} | _], Cache) ->
    {Star, Jie} = item_data:get_star_jie(Bid),
    NameT = partner_holy_eqm_data:get_holy_set_name(SetId),
    Name = string_util:sub(NameT, 6),
    case [I || I = #item{base_id = BidT, set_id = SetIdT} <-  HolyEqm, SetId == SetIdT andalso item_data:get_star_jie(BidT) == {Star, Jie}] of
        L when length(L) == 4 ->
            NCache = Cache#{holy_eqpt_star => Star, holy_eqpt_name => Name, holy_eqpt_jie => Jie},
            role_trigger:fire([#r_evt_partner_holy_eqpt{cache = NCache}], Role);
        _ ->
            Role
    end.
can_dress(Role = #role{lev = RLev}, PartnerId, ItemId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        false ->
            {false, ?T("找不到该英雄")};
        P = #partner{star = Star} ->
            case package:fetch(?package_type_eqm, ItemId, Role) of
                false ->
                    {false, ?T("找不到该装备")};
                {ok, Item = #item{}} ->
                    case is_holy_eqm(Item) of
                        true ->
                            case Star >= partner_holy_eqm_data:get_const(open_star_condition) of
                                true ->
                                    WorldLev = world_lev:get_world_lev(),
                                    case (RLev >= partner_holy_eqm_data:get_const(open_lev_condition) andalso WorldLev >= partner_holy_eqm_data:get_const(open_worldlev_condition))
                                        orelse RLev >= partner_holy_eqm_data:get_const(open_lev_second_condition) of
                                        true ->
                                            {ok, P, Item};
                                        _ ->
                                            {false, ?T("不满足穿戴条件")}
                                    end;
                                _ ->
                                    {false, ?T("不满足穿戴条件")}
                            end;
                        _ ->
                            {false, ?T("该物品不是神装")}
                    end
            end
    end.

%% 卸下神装
-spec drop_holy_eqm(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
drop_holy_eqm(Role = #role{partner_bag = PB = #partner_bag{partner_list = PartnerList}}, PartnerId, 0) ->
    case partner_lib:get_partner(Role, PartnerId) of
        false ->
            {false, ?T("找不到该英雄")};
        #partner{holy_eqm = []} ->
            {false, ?T("没有可卸下的神装哦")};
        Partner = #partner{holy_eqm = HolyEqm} ->
            Gain = format:val_to_gain(HolyEqm, change),
            case role_gain:do(Role, Gain) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?LS("神装穿戴"), util:fbin("神装一键卸下, 伙伴id:~w", [PartnerId])),
                    NPartner = Partner#partner{holy_eqm = []},
                    NewPartner = partner_lib:calc_attr(NRole, NPartner),
                    NewPB = PB#partner_bag{partner_list = lists:keystore(PartnerId, #partner.id, PartnerList, NewPartner)},
                    NRole0 = NRole#role{partner_bag = NewPB},
                    NewRole = partner_lib:ref_formation_attr(NRole0, PartnerId),
                    NewRole3 = cystal_resonate:fire(NewRole),
                    push_partner_holy_eqm(NewPartner),
                    {ok, NewRole3}
            end
    end;
drop_holy_eqm(Role = #role{partner_bag = PB = #partner_bag{partner_list = PartnerList}}, PartnerId, ItemId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        false ->
            {false, ?T("找不到该英雄")};
        #partner{holy_eqm = []} ->
            {false, ?T("没有可卸下的神装哦")};
        Partner = #partner{holy_eqm = HolyEqm} ->
            case lists:keyfind(ItemId, #item.id, HolyEqm) of
                Item = #item{} ->
                    Gain = format:val_to_gain([Item], change),
                    case role_gain:do(Role, Gain) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole, ?LS("神装穿戴"), util:fbin("神装卸下, 伙伴id:~w, 部位:~w", [PartnerId, ItemId])),
                            NPartner = Partner#partner{holy_eqm = lists:keydelete(ItemId, #item.id, HolyEqm)},
                            NewPartner = partner_lib:calc_attr(NRole, NPartner),
                            NewPB = PB#partner_bag{partner_list = lists:keystore(PartnerId, #partner.id, PartnerList, NewPartner)},
                            NRole0 = NRole#role{partner_bag = NewPB},
                            NewRole = partner_lib:ref_formation_attr(NRole0, PartnerId),
                            push_partner_holy_eqm(NewPartner),
                            NewRole3 = cystal_resonate:fire(NewRole),
                            {ok, NewRole3}
                    end;
                _ ->
                    {false, ?T("找不到该神装")}
            end
    end.

%% 神装重置
-spec holy_eqm_ref(#role{}, pos_integer(), pos_integer(), list()) -> {ok, #role{}} | {false, bitstring()}.
holy_eqm_ref(Role, 0, ItemId, LockPosL) ->
    case get_holy_eqm(Role, 0, ItemId, LockPosL) of
        {false ,Msg} ->
            {false, Msg};
        {ok, OldItem = #item{base_id = BaseId, holy_eqm_attr = HolyEqmAttr}} ->
            LossCfg = partner_holy_eqm_data:get_ref_loss(BaseId),
            LockLen = length(LockPosL),
            LockLossGold = list_util:keyfind(LockLen, partner_holy_eqm_data:get_const(lock_pay_diamon), 0),
            LossData = LossCfg ++ [{?assets_gold, LockLossGold}],
            Loss = format:val_to_loss(LossData, holy_eqm_ref),
            case LossCfg =:= [] of
                true ->
                    {false, ?T("该神装无法洗练")};
                _ ->
                    case role_gain:do_notice(Role, Loss) of
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {ok, NRole = #role{p_eqm = Package}} ->
                            case partner_holy_eqm_data:get_rand_attr_group(BaseId) of
                                {PosMax, GroupId} when PosMax > 0 andalso GroupId > 0 ->
                                    case check_can_ref(LockPosL, PosMax, GroupId, HolyEqmAttr) of
                                        true ->
                                            RandList = partner_holy_eqm_data:attr_rand_list(GroupId),
                                            RepeatAttrL = [AttrIdT || {PosT, AttrIdT, _} <- HolyEqmAttr, lists:member(PosT, LockPosL)],
                                            case do_ref_attr(PosMax, RandList, LockPosL, RepeatAttrL, OldItem) of
                                                {false, Msg} ->
                                                    {false, Msg};
                                                {ok, NewItemT = #item{data = ExtraData, extra = ExtraCli, holy_eqm_attr = NewHolyEqmAttr}} ->
                                                    OldLossAcc = list_util:keyfind(?item_data_extra_holy_eqm_ref_loss, ExtraData, []),
                                                    NewLossAcc = item_lib:merge(LossData, OldLossAcc),
                                                    NewExtraData = lists:keystore(?item_data_extra_holy_eqm_ref_loss, 1, ExtraData, {?item_data_extra_holy_eqm_ref_loss, NewLossAcc}),
                                                    RefTime = list_util:keyfind(?item_extra_holy_eqm_actual_ref_time, ExtraCli, 0),
                                                    NewExtraCli = lists:keystore(?item_extra_holy_eqm_actual_ref_time, 1, ExtraCli, {?item_extra_holy_eqm_actual_ref_time, RefTime + 1}),
                                                    NewItem = NewItemT#item{data = NewExtraData, extra = NewExtraCli},
                                                    {ok, NewPackage, _} = package:fresh_item(OldItem, NewItem, Package, NRole),
                                                    log:log_gain(Loss, Role, NRole, ?LS("神装洗练"), util:fbin("神装Id:~w, 基础ID:~w 锁住属性:~w 新属性:~w", [ItemId, BaseId, LockPosL, NewHolyEqmAttr])),
                                                    NewRole = NRole#role{p_eqm = NewPackage},
                                                    NewRole1 = cystal_resonate:fire(NewRole),
                                                    NewRole2 = role_trigger:fire([#evt_holy_eqm_ref{}], NewRole1),
                                                    {ok, NewRole2}
                                            end;
                                        _ ->
                                            {false, ?T("锁定的属性都达到了最大值")}
                                    end;
                                _ ->
                                    {false, ?T("该神装无法洗练")}
                            end
                    end
            end
    end;
holy_eqm_ref(Role, PartnerId, ItemId, LockPosL) ->
    case get_holy_eqm(Role, PartnerId, ItemId, LockPosL) of
        {false ,Msg} ->
            {false, Msg};
        {ok, Partner = #partner{holy_eqm = HolyEqm}, OldItem = #item{base_id = BaseId, holy_eqm_attr = HolyEqmAttr}} ->
            LossCfg = partner_holy_eqm_data:get_ref_loss(BaseId),
            LockLen = length(LockPosL),
            LockLossGold = list_util:keyfind(LockLen, partner_holy_eqm_data:get_const(lock_pay_diamon), 0),
            LossData = LossCfg ++ [{?assets_gold, LockLossGold}],
            Loss = format:val_to_loss(LossData, holy_eqm_ref),
            case LossCfg =:= [] of
                true ->
                    {false, ?T("该神装无法洗练")};
                _ ->
                    case role_gain:do_notice(Role, Loss) of
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {ok, NRole = #role{partner_bag = PB = #partner_bag{partner_list = PL}}} ->
                            case partner_holy_eqm_data:get_rand_attr_group(BaseId) of
                                {PosMax, GroupId} when PosMax > 0 andalso GroupId > 0 ->
                                    case check_can_ref(LockPosL, PosMax, GroupId, HolyEqmAttr) of
                                        true ->
                                            RandList = partner_holy_eqm_data:attr_rand_list(GroupId),
                                            RepeatAttrL = [AttrIdT || {PosT, AttrIdT, _} <- HolyEqmAttr, lists:member(PosT, LockPosL)],
                                            case do_ref_attr(PosMax, RandList, LockPosL, RepeatAttrL, OldItem) of
                                                {false, Msg} ->
                                                    {false, Msg};
                                                {ok, NewItemT = #item{data = ExtraData, extra = ExtraCli, holy_eqm_attr = NewHolyEqmAttr}} ->
                                                    OldLossAcc = list_util:keyfind(?item_data_extra_holy_eqm_ref_loss, ExtraData, []),
                                                    NewLossAcc = item_lib:merge(LossData, OldLossAcc),
                                                    NewExtraData = lists:keystore(?item_data_extra_holy_eqm_ref_loss, 1, ExtraData, {?item_data_extra_holy_eqm_ref_loss, NewLossAcc}),
                                                    RefTime = list_util:keyfind(?item_extra_holy_eqm_actual_ref_time, ExtraCli, 0),
                                                    NewExtraCli = lists:keystore(?item_extra_holy_eqm_actual_ref_time, 1, ExtraCli, {?item_extra_holy_eqm_actual_ref_time, RefTime + 1}),
                                                    NewItem = NewItemT#item{data = NewExtraData, extra = NewExtraCli},
                                                    NewHolyEqm = lists:keystore(ItemId, #item.id, HolyEqm, NewItem),
                                                    NewPartner = Partner#partner{holy_eqm = NewHolyEqm},
                                                    NewPL = lists:keystore(PartnerId, #partner.id, PL, NewPartner),
                                                    NewPB = PB#partner_bag{partner_list = NewPL},
                                                    log:log_gain(Loss, Role, NRole, ?LS("神装洗练"), util:fbin("神装Id:~w, 伙伴ID:~w 基础ID:~w 锁住属性:~w 新属性:~w", [ItemId, PartnerId, BaseId, LockPosL, NewHolyEqmAttr])),
                                                    NewRole = NRole#role{partner_bag = NewPB},
                                                    push_partner_holy_eqm(NewPartner),
                                                    NewRole2 = holy_eqm_lottery:fire_open(NewRole, fire),
                                                    NewRole3 = cystal_resonate:fire(NewRole2),
                                                    NewRole4 = role_trigger:fire([#evt_holy_eqm_ref{}], NewRole3),
                                                    {ok, NewRole4}
                                            end;
                                        _ ->
                                            {false, ?T("锁定的属性都达到了最大值")}
                                    end;
                                _ ->
                                    {false, ?T("该神装无法洗练")}
                            end
                    end
            end
    end.

do_ref_attr(0, _RandList, _LockPosL, _RepeatAttrL, Item) ->
    {ok, Item};
do_ref_attr(Pos, RandList, LockPosL, RepeatAttrL, Item = #item{base_id = BaseId, data = ExtraData, holy_eqm_attr = HolyEqmAttr}) ->
    PosL = list_util:keyfind(?item_data_extra_holy_eqm_ref_time, ExtraData, []),
    RefTime = list_util:keyfind(Pos, PosL, 1),
    NewPos = Pos + 100,
    case lists:keyfind(Pos, 1, HolyEqmAttr) of
        {_, AttrId, OldVal} ->
            {_, GroupId} = partner_holy_eqm_data:get_rand_attr_group(BaseId),
            AttrMaxL = partner_holy_eqm_data:get_group_max(GroupId),
            case lists:keyfind(AttrId, 1, AttrMaxL) of
                {_, MaxValLimit, _} when OldVal >= MaxValLimit ->
                    case lists:member(Pos, LockPosL) of
                        true -> %% 已达到最大值且被锁住了，则不管了
                            NewHolyEqmAttr = lists:keystore(NewPos, 1, HolyEqmAttr, {NewPos, AttrId, OldVal}),
                            NewPosL = lists:keystore(Pos, 1, PosL, {Pos, RefTime + 1}),
                            NewExtraData = lists:keystore(?item_data_extra_holy_eqm_ref_time, 1, ExtraData, {?item_data_extra_holy_eqm_ref_time, NewPosL}),
                            do_ref_attr(Pos - 1, RandList, LockPosL, RepeatAttrL, Item#item{holy_eqm_attr = NewHolyEqmAttr, data = NewExtraData});
                        _ ->  %% 没被锁住，则只在其他属性的最大值里寻找
                            RandListT = [D || D = #holy_eqm_attr_data{time_min = TimeMin, time_max = TimeMax} <- RandList, RefTime >= TimeMin, RefTime =< TimeMax],
                            if
                                RandListT == [] -> {false, ?T("已经达到最大洗练次数")};
                                true ->
                                    Fun = fun(#holy_eqm_attr_data{attr = AttrIdT}) ->
                                        case lists:keyfind(AttrIdT, 1, AttrMaxL) of
                                            {_, _, ?true} -> true;
                                            _ -> not lists:member(AttrIdT, RepeatAttrL)
                                        end
                                          end,
                                    RandList1 = lists:filter(Fun, RandListT),
                                    RandData = util:rand_list(RandList1, #holy_eqm_attr_data.reset_pro),
                                    NewAttrId = RandData#holy_eqm_attr_data.attr,
                                    case lists:keyfind(NewAttrId, 1, AttrMaxL) of
                                        {_, NewVal, _} ->
                                            NewHolyEqmAttr = lists:keystore(NewPos, 1, HolyEqmAttr, {NewPos, NewAttrId, NewVal}),
                                            NewPosL = lists:keystore(Pos, 1, PosL, {Pos, RefTime + 1}),
                                            NewExtraData = lists:keystore(?item_data_extra_holy_eqm_ref_time, 1, ExtraData, {?item_data_extra_holy_eqm_ref_time, NewPosL}),
                                            do_ref_attr(Pos - 1, RandList, LockPosL, [NewAttrId | RepeatAttrL], Item#item{holy_eqm_attr = NewHolyEqmAttr, data = NewExtraData});
                                        _ ->
                                            ?ERR("~w神装的~w属性没有最大值限制", [BaseId, AttrId]),
                                            {false, ?T("暂时无法重置，请与客服联系")}
                                    end
                            end
                    end;
                {_, _, _} ->
                    RandList1 = case lists:member(Pos, LockPosL) of
                                    true ->
                                        [D || D = #holy_eqm_attr_data{attr = AttrIdT, time_min = TimeMin, time_max = TimeMax} <- RandList, AttrIdT =:= AttrId, RefTime >= TimeMin, RefTime =< TimeMax];
                                    _ ->
                                        RandListT = [D || D = #holy_eqm_attr_data{time_min = TimeMin, time_max = TimeMax} <- RandList, RefTime >= TimeMin, RefTime =< TimeMax],
                                        Fun = fun(#holy_eqm_attr_data{attr = AttrIdT}) ->
                                                case lists:keyfind(AttrIdT, 1, AttrMaxL) of
                                                    {_, _, ?true} -> true;
                                                    _ -> not lists:member(AttrIdT, RepeatAttrL)
                                                end
                                            end,
                                        lists:filter(Fun, RandListT)
                                end,
                    if
                        RandList1 == [] -> {false, ?T("已经达到最大洗练次数")};
                        true ->
                            RandData = util:rand_list(RandList1, #holy_eqm_attr_data.reset_pro),
                            NewAttrId = RandData#holy_eqm_attr_data.attr,
                            {MinVal, MaxVal} = RandData#holy_eqm_attr_data.val_range,
                            NewValT = util:rand(MinVal, MaxVal),
                            case lists:keyfind(NewAttrId, 1, AttrMaxL) of
                                {_, MaxValLimit, _} ->
                                    NewVal = util:if_true(NewValT > MaxValLimit, MaxValLimit, NewValT),
                                    NewHolyEqmAttr = lists:keystore(NewPos, 1, HolyEqmAttr, {NewPos, NewAttrId, NewVal}),
                                    NewPosL = lists:keystore(Pos, 1, PosL, {Pos, RefTime + 1}),
                                    NewExtraData = lists:keystore(?item_data_extra_holy_eqm_ref_time, 1, ExtraData, {?item_data_extra_holy_eqm_ref_time, NewPosL}),
                                    do_ref_attr(Pos - 1, RandList, LockPosL, [NewAttrId | RepeatAttrL], Item#item{holy_eqm_attr = NewHolyEqmAttr, data = NewExtraData});
                                _ ->
                                    ?ERR("~w神装的~w属性没有最大值限制", [BaseId, NewAttrId]),
                                    {false, ?T("暂时无法重置，请与客服联系")}
                            end
                    end;
                _ ->
                    ?ERR("~w神装的~w属性没有最大值限制", [BaseId, AttrId]),
                    {false, ?T("暂时无法重置，请与客服联系")}
            end;
        _ ->
            {false, ?T("神装出问题了")}
    end.

%% 检查是否可洗练
check_can_ref([], _PosMax, _GroupId, _HolyEqmAttr) ->
    true;
check_can_ref(LockPosL, PosMax, GroupId, HolyEqmAttr) ->
    AttrMaxL = partner_holy_eqm_data:get_group_max(GroupId),
    Fun = fun(Pos) ->
            case lists:keyfind(Pos, 1, HolyEqmAttr) of
                {_, AttrId, OldVal} ->
                    case lists:keyfind(AttrId, 1, AttrMaxL) of
                        {_, MaxValLimit, _} when OldVal >= MaxValLimit -> true;
                        _ -> false
                    end;
                _ -> false
            end
        end,
    Flag = lists:all(Fun, LockPosL),
    not (Flag andalso PosMax =:= length(LockPosL)).  %% 若所有被锁的属性都已经刷新到最大值时，则不让继续刷新

%% 神装保存重置属性
-spec holy_eqm_ref_save(#role{}, pos_integer(), pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
holy_eqm_ref_save(Role = #role{p_eqm = Package}, 0, ItemId) ->
    case package:fetch(?package_type_eqm, ItemId, Role) of
        {ok, OldItem = #item{holy_eqm_attr = HolyEqmAttr}} ->
            NewHolyEqmAttr = [{Pos - 100, AttrId, Val} || {Pos, AttrId, Val} <- HolyEqmAttr, Pos > 100],
            case NewHolyEqmAttr =:= [] of
                true ->
                    {false, ?T("没有可保存的属性")};
                _ ->
                    NewItem = OldItem#item{holy_eqm_attr = NewHolyEqmAttr},
                    {ok, NewPackage, _} = package:fresh_item(OldItem, NewItem, Package, Role),
                    {ok, Role#role{p_eqm = NewPackage}}
            end;
        _ ->
            {false, ?T("找不到该神装")}
    end;
holy_eqm_ref_save(Role = #role{partner_bag = PB = #partner_bag{partner_list = PL}}, PartnerId, ItemId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        Partner = #partner{holy_eqm = HolyEqm} ->
            case lists:keyfind(ItemId, #item.id, HolyEqm) of
                OldItem = #item{holy_eqm_attr = HolyEqmAttr} ->
                    NewHolyEqmAttr = [{Pos - 100, AttrId, Val} || {Pos, AttrId, Val} <- HolyEqmAttr, Pos > 100],
                    case NewHolyEqmAttr =:= [] of
                        true ->
                            {false, ?T("没有可保存的属性")};
                        _ ->
                            NewItem = OldItem#item{holy_eqm_attr = NewHolyEqmAttr},
                            NewPartnerT = Partner#partner{holy_eqm = lists:keystore(ItemId, #item.id, HolyEqm, NewItem)},
                            NewPartner = partner_lib:calc_attr(Role, NewPartnerT),
                            NewPL = lists:keystore(PartnerId, #partner.id, PL, NewPartner),
                            NewPB = PB#partner_bag{partner_list = NewPL},
                            NRole = Role#role{partner_bag = NewPB},
                            NewRole = partner_lib:ref_formation_attr(NRole, PartnerId),
                            push_partner_holy_eqm(NewPartner),
                            NewRole2 = holy_eqm_lottery:fire_open(NewRole, fire),
                            {ok, NewRole2}
                    end;
                _ ->
                    {false, ?T("找不到该神装")}
            end;
        _ ->
            {false, ?T("未知的英雄")}
    end.

%% @doc 神装出售
-spec holy_eqm_sell(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
holy_eqm_sell(Role, Id) when is_list(Id) ->
    case holy_eqm_sell_info(Role, Id) of
        {false, Msg} ->
            {false, Msg};
        {ok, []} ->
            {false, ?T("该物品无法出售")};
        {ok, Value} ->
            Loss = [#loss{label = eqm_item_id, val = [{IdT, 1}|| IdT <- Id]}],
            Gain = format:val_to_gain(Value, holy_eqm_sell),
            case role_gain:do_notice(Role, Loss ++ Gain) of
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, NRole} ->
                    log:log_gain(Loss ++ Gain, Role, NRole, ?LS("神装出售"), util:fbin(?T("神装出售:id:~w"), [Id])),
                    {ok, NRole}
            end
    end;
holy_eqm_sell(Role, Id) ->
    case holy_eqm_sell_info(Role, Id) of
        {false, Msg} ->
            {false, Msg};
        {ok, []} ->
            {false, ?T("该物品无法出售")};
        {ok, Value} ->
            Loss = [#loss{label = eqm_item_id, val = [{Id, 1}]}],
            Gain = format:val_to_gain(Value, holy_eqm_sell),
            case role_gain:do_notice(Role, Loss ++ Gain) of
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, NRole} ->
                    log:log_gain(Loss ++ Gain, Role, NRole, ?LS("神装出售"), util:fbin(?T("神装出售:id:~w"), [Id])),
                    {ok, NRole}
            end
    end.

%% 查看神装出售获得
-spec holy_eqm_sell_info(#role{}, pos_integer()) ->  {false, bitstring()} | {ok, list()}.
holy_eqm_sell_info(Role, Id) when is_list(Id) ->
    Fun = fun(IdT, {Acc1, Acc2}) ->
        case holy_eqm_sell_info(Role, IdT) of
            {ok, AllValue} ->
                {item_lib:merge(Acc1, AllValue), Acc2};
            _ ->
                {Acc1, ?T("存在无法出售的物品")}
        end
    end,
    case lists:foldl(Fun, {[], <<>>}, Id) of
        {L, <<>>} -> {ok, L};
        {_, Msg} -> {false, Msg}
    end;
holy_eqm_sell_info(Role, Id) ->
    case package:fetch(?package_type_eqm, Id, Role) of
        {ok, I = #item{base_id = BaseId, data = ExtraData}} ->
            case item_data:get(BaseId) of
                #item_base{value = ValueT} ->
                    case is_holy_eqm(I) of
                        true ->
                            LossAcc = list_util:keyfind(?item_data_extra_holy_eqm_ref_loss, ExtraData, []),
                            ReturnRate = partner_holy_eqm_data:get_const(clear_return),
                            Fun = fun({BidT, NumT}, Acc) ->
                                case lists:keyfind(BidT, 1, ReturnRate) of
                                    {_, Rate} ->
                                        NewNumT = util:uround(NumT * Rate / 1000),
                                        [{BidT, NewNumT} | Acc];
                                    _ ->
                                        Acc
                                end
                                  end,
                            ReturnLoss = lists:foldl(Fun, [], LossAcc),
                            AllValue = item_lib:merge(ValueT, ReturnLoss),
                            {ok, AllValue};
                        _ ->
                            {false, ?T("该物品不能出售")}
                    end;
                _ ->
                    {false, ?T("物品已不存在")}
            end;
        _ ->
            {false, ?T("物品不存在")}
    end.

%% 查找神装
get_holy_eqm(Role, 0, Id, LockPosL) ->
    case package:fetch(?package_type_eqm, Id, Role) of
        {ok, OldItem = #item{holy_eqm_attr = HolyEqmAttr}} ->
            Fun = fun(Pos) -> lists:keymember(Pos, 1, HolyEqmAttr) andalso Pos < 100 end,
            case lists:all(Fun, LockPosL) of
                true ->
                    {ok, OldItem};
                _ ->
                    {false, ?T("锁住了不存在的属性")}
            end;
        _ ->
            {false, ?T("找不到该神装")}
    end;
get_holy_eqm(Role, PartnerId, Id, LockPosL) ->
    case partner_lib:get_partner(Role, PartnerId) of
        P = #partner{holy_eqm = HolyEqm} ->
            case lists:keyfind(Id, #item.id, HolyEqm) of
                I = #item{holy_eqm_attr = HolyEqmAttr} ->
                    Fun = fun(Pos) -> lists:keymember(Pos, 1, HolyEqmAttr) andalso Pos < 100 end,
                    case lists:all(Fun, LockPosL) of
                        true ->
                            {ok, P, I};
                        _ ->
                            {false, ?T("锁住了不存在的属性")}
                    end;
                _ ->
                    {false, ?T("找不到该神装")}
            end;
        _ ->
            {false, ?T("未知的英雄")}
    end.

%% @doc 判断是否神装
-spec is_holy_eqm(#item{}) -> false | true.
is_holy_eqm(#item{type = Type}) ->
    lists:member(Type, ?all_partner_holy_eqm_type).

%% 显示神装属性
-spec show_holy_eqm_attr(#role{}, pos_integer()) -> tuple() | false.
show_holy_eqm_attr(Role, PartnerId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        P = #partner{} ->
            {AllAttr, Power} = partner_lib:show_holy_eqm_gen_attr(Role, P),
            {AllAttr, Power};
        _ ->
            false
    end.