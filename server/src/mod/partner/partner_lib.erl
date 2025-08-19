%%----------------------------------------------------
%% "英雄公共接口"
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(partner_lib).
-export([
    calc_attr/2
    ,calc_attr_n/2
    ,calc_attr_add_field/2
    ,calc_power/1
    ,get_max_partner/2
    ,get_max_lev_partner/2
    ,get_partner_lev/2
    ,get_partner/2
    ,get_partner_by_bid/2
    ,partner_type/1
    ,get_power/2
    ,get_eqm_score/1
    ,partnner_get_atom_attr/3
    ,partner_base_power/1
    ,gen_guild_skill_attr/2
    ,gen_attr/2
    ,show_holy_eqm_gen_attr/2
    ,to_cli/1
    ,gen_fight_object/3
    ,gen_fight_object/5
    ,gen_fight_object/6
    ,gen_fight_object_role/4
    ,rare_type_name/1
    ,check_open/2
    ,ref_partner_by_type/3
    ,ref_partner_by_type2/3
    ,ref_partner_by_camp/3
    ,ref_partner_by_camp2/3
    ,get_star/1
    ,get_partner_star/2
    ,ref_formation_attr/2
    ,expend_to_market/2
    ,ref_partner_stronger/1
    ,get_partner_break_max_lev/1
    ,get_partner_skills1/1
    ,get_all_skills/1
    ,get_partner_formations/3
    ,calc_all_attr_no_push/1
    ,do_remove_skills/1

    ,get_break_by_lev/1

    ,hase_partner_by_star/3
    ,get_partner_cfg_skill/2
]).
-export([
    gm_set_lev/2
    ,gm_set_star/3
    ,gm_break/2
    ,gm_delete/2
    ,gm_partner_num/1
    ,gm_del_partner/4
]).

-include("common.hrl").
-include("role.hrl").
-include("role_misc.hrl").
-include("partner.hrl").
-include("attr.hrl").
-include("mail.hrl").
-include("log.hrl").
-include("trigger.hrl").
-include("gain.hrl").
-include("item.hrl").
-include("combat.hrl").
-include("dungeon.hrl").
-include("replay_hall.hrl").

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%% 
%% GM函数
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% @doc GM:英雄等级
gm_set_lev(Role = #role{partner_bag = PB = #partner_bag{partner_list = PartnerList}}, Lev) ->
    PartnerList1 = [P#partner{lev = min(Lev, partner:get_max_lev(P))}||P = #partner{}<-PartnerList],
    PartnerList2 = [calc_attr(Role, P)||P = #partner{}<-PartnerList1],
    NewRole = Role#role{partner_bag = PB#partner_bag{partner_list = PartnerList2}},
    partner:push_all_partner(NewRole),
    {ok, NewRole}.

%% @doc GM:英雄星级
gm_set_star(Role = #role{partner_bag = PB = #partner_bag{partner_list = PartnerList}}, Bid, StarT) ->
    Stars = partner_data:get_stars_by_bid(Bid),
    Star1 = max(lists:min(Stars), StarT),
    Star = min(lists:max(Stars), Star1),
    Fun = fun(P = #partner{bid = BidT}, Acc) ->
        case BidT == Bid of
            true ->
                NewP = partner_lib:calc_attr(Role, P#partner{star = Star}),
                [NewP|Acc];
            _ ->
                [P|Acc]
        end
    end,
    PartnerList2 = lists:foldl(Fun, [], PartnerList),
    NewRole = Role#role{partner_bag = PB#partner_bag{partner_list = PartnerList2}},
    partner:push_all_partner(NewRole),
    {ok, NewRole}.

%% @doc GM:伙伴进阶
gm_break(Role = #role{partner_bag = PB = #partner_bag{partner_list = PartnerList}}, BeakLev) ->
    PartnerList1 = [P#partner{break_lev = min(BeakLev, get_partner_break_max_lev(P))}||P = #partner{}<-PartnerList],
    PartnerList2 = [calc_attr(Role, P)||P = #partner{}<-PartnerList1],
    NewRole = Role#role{partner_bag = PB#partner_bag{partner_list = PartnerList2}},
    partner:push_all_partner(NewRole),
    {ok, NewRole}.

%% @doc GM:伙伴清空
gm_delete(Role = #role{partner_bag = PB = #partner_bag{partner_list = PL}}, DelStar) ->
    {NewPL, DecPL} =  lists:partition(fun(#partner{star = Star}) -> Star >= DelStar end, PL),
    NewRole = Role#role{partner_bag = PB#partner_bag{partner_list = NewPL}, m_formation = formation_lib:init(Role)},
    partner:push_all_partner(NewRole),
    DecId = [DId || #partner{id = DId} <- DecPL],
    sys_conn:pack_send(11006, {DecId}),
    {ok, NewRole}.

%% @doc GM:统计伙伴数量
gm_partner_num(#role{partner_bag = #partner_bag{partner_list = PList}}) ->
    Fun = fun(#partner{bid = Bid, star = Star}, Acc) ->
        case lists:keyfind(Bid, 1, Acc) of
            {Bid, Num, Stars} ->
                lists:keystore(Bid, 1, Acc, {Bid, Num + 1, [Star | Stars]});
            _ ->
                lists:keystore(Bid, 1, Acc, {Bid, 1, [Star]})
        end
    end,
    lists:foldl(Fun , [], PList).

%% @doc GM:删除伙伴
gm_del_partner(Role = #role{partner_bag = PB = #partner_bag{partner_list = PList}}, Bid, Star, Num) ->
    NowPartners = [P || P = #partner{bid = BidT, star = StarT}<- PList, Bid == BidT andalso StarT == Star],
    case length(NowPartners) < Num of
        true ->
            ?INFO("扣除伙伴失败~w", [{length(NowPartners), Num}]),
            Role;
        _ ->
            {DelPartners, _} = list_util:split(Num, NowPartners),
            NewPList = PList -- DelPartners,
            Role#role{partner_bag = PB#partner_bag{partner_list = NewPList}}
    end.


%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%% 
%% 接口函数
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% @doc 获取英雄最大进阶次数
get_partner_break_max_lev(#partner{bid = Bid, type = Type}) ->
    #partner_base_data{break_id = BreakId} = partner_data:get_base(Bid),
    lists:max(partner_data:get_break_levs({Type, BreakId})).

%% @doc 查找N个星级、等级、战力最高的非赋能英雄（这三项依次倒序排序）
get_max_partner(#role{partner_bag = #partner_bag{partner_list = PartnerList}}, Num) ->
    PartnerList1 = [P || P = #partner{end_time = EndTime} <- PartnerList, EndTime =:= 0],
    List = lists:sublist(list_util:mkeysort2([{r, #partner.star}, {r, #partner.lev}, {r, #partner.power}], PartnerList1), Num),
    List.

%% @doc 查找N个等级、战力最高的非赋能英雄(包含共鸣英雄)（依次倒序排序）
get_max_lev_partner(#role{partner_bag = #partner_bag{partner_list = PartnerList}}, Num) ->
    Fun = fun(#partner{end_time = EndTime}, Acc) when EndTime =/= 0 ->
            Acc;
        (#partner{id = Id, power = Power, lev = Lev, resonate_lev = RLev}, Acc) ->
            case RLev =:= 0 of
                true ->
                    [{Id, Lev, Power} | Acc];
                _ ->
                    [{Id, RLev, Power} | Acc]
            end
    end,
    PartnerList1 = lists:foldl(Fun, [], PartnerList),
    List = lists:sublist(list_util:mkeysort2([{r, 2}, {r, 3}], PartnerList1), Num),
    List.

get_partner_lev(Role, PartnerId) ->
    case get_partner(Role, PartnerId) of
        #partner{lev = _Lev, resonate_lev = RLev} when RLev =/= 0 ->
            RLev;
        #partner{lev = Lev, resonate_lev = _RLev} ->
            Lev;
        _ ->
            0
    end.

%% @doc 通关当前等级 计算出最大突破次数
-spec get_break_by_lev(#partner{}) -> integer().
get_break_by_lev(P = #partner{lev = Lev}) ->
    MaxBreakLev = get_partner_break_max_lev(P),
    min(MaxBreakLev, partner_data:get_break_by_lev(Lev)).

%% @doc 查找英雄
-spec get_partner(#role{}, pos_integer()) -> false | #partner{}.
get_partner(#role{partner_bag = #partner_bag{partner_list = PartnerList}}, PartnerId) ->
    get_partner(PartnerList, PartnerId);
get_partner(#role_robot{partners = PartnerList}, PartnerId) ->
    get_partner(PartnerList, PartnerId);
get_partner(PartnerList, PartnerId) ->
    case lists:keyfind(PartnerId, #partner.id, PartnerList) of
        P = #partner{} -> P;
        _ -> false
    end.

-spec get_partner_by_bid(#role{}, pos_integer()) -> false | #partner{}.
get_partner_by_bid(#role{partner_bag = #partner_bag{partner_list = PartnerList}}, PartnerBid) ->
    get_partner_by_bid(PartnerList, PartnerBid);
get_partner_by_bid(PartnerList, PartnerBid) ->
    case lists:keyfind(PartnerBid, #partner.bid, PartnerList) of
        P = #partner{} -> P;
        _ -> false
    end.

%% @doc 是否拥有指定bid 大于等于指定星级的伙伴
-spec hase_partner_by_star(#role{}, pos_integer(), pos_integer()) -> false | true.
hase_partner_by_star(Role = #role{p_bag = Bag, partner_bag = #partner_bag{partner_list = PL}}, Bid, Star) ->
    HasPartner = [{BidT, StarT} || #partner{bid = BidT, star = StarT, end_time = EndTimeT} <- PL, BidT == Bid andalso (StarT >= Star) andalso EndTimeT == 0] =/= [],
    SkinIds = partner_data:get_constant(reborn_skin_id),
    HasSkin = partner_skin:has_skin(Role, [SkinIdT || {SkinIdT, _} <- SkinIds]),
    ItemIds = [ItemIdT || {_, ItemIdT} <- SkinIds],
    ItemNum = lists:sum([begin case package:count(by_base_id, Bid0, Bag) of
                                   {_, CountT} -> CountT;
                                   _ -> 0
                               end end|| Bid0 <- ItemIds]),
    HasItem = ItemNum > 0,
    HasSkin orelse HasPartner orelse HasItem.

%% @doc 获取英雄总星数
-spec get_star(#role{}) -> pos_integer().
get_star(#role{partner_bag = #partner_bag{partner_list = PartnerList, max_star = MaxStar}}) ->
    max(MaxStar, lists:sum([Star||#partner{star = Star} <- PartnerList])).

%% @doc 获取英雄战力
-spec get_power(#role{} | #role_robot{}, pos_integer() | list()) -> pos_integer().
get_power(#role_robot{partners = PartnerList}, PartnerId) ->
    get_power(PartnerList, PartnerId);
get_power(#role{partner_bag = #partner_bag{partner_list = PartnerList}}, PartnerId) ->
    get_power(PartnerList, PartnerId);
get_power(PartnerList, PartnerIds) when is_list(PartnerIds) ->
    lists:sum([Power || #partner{power = Power, id = Id} <- PartnerList, lists:member(Id, PartnerIds)]);
get_power(PartnerList, PartnerId) ->
    case lists:keyfind(PartnerId, #partner.id, PartnerList) of
        #partner{power = Power} -> Power;
        _ -> 0
    end.

%% @doc 获取英雄星数
-spec get_partner_star(#role{} | #role_robot{}, pos_integer() | list()) -> pos_integer().
get_partner_star(#role_robot{partners = PartnerList}, PartnerId) ->
    get_partner_star(PartnerList, PartnerId);
get_partner_star(#role{partner_bag = #partner_bag{partner_list = PartnerList}}, PartnerId) ->
    get_partner_star(PartnerList, PartnerId);
get_partner_star(PartnerList, PartnerIds) when is_list(PartnerIds) ->
    lists:sum([Star || #partner{star = Star, id = Id} <- PartnerList, lists:member(Id, PartnerIds)]);
get_partner_star(PartnerList, PartnerId) ->
    case lists:keyfind(PartnerId, #partner.id, PartnerList) of
        #partner{star = Star} -> Star;
        _ -> 0
    end.

%% 获取布阵英雄
-spec get_partner_formations(list(), #role{}, binary()) -> binary().
get_partner_formations([], _Role, Str) ->
    Str;
get_partner_formations([Id | Other], Role, Str) ->
    case partner_lib:get_partner(Role, Id) of
        #partner{bid = PBid} ->
            #partner_base_data{name = PName} = partner_data:get_base(PBid),
            NStr = case Str of
                       <<>> -> PName;
                       _ -> <<Str/binary, "，"/utf8, PName/binary>>
                   end,
            get_partner_formations(Other, Role, NStr);
        _ ->
            get_partner_formations(Other, Role, Str)
    end.

%% @doc 英雄类型
-spec partner_type(pos_integer()) -> non_neg_integer().
partner_type(PartnerBid) ->
    case partner_data:get_base(PartnerBid) of
        #partner_base_data{type = Type} -> Type;
        _ -> 0
    end.

% @doc 获取英雄指定属性值
-spec partnner_get_atom_attr(#role{}, pos_integer(), atom()) -> non_neg_integer().
partnner_get_atom_attr(Role, PartnerId, Atom) ->
    case get_partner(Role, PartnerId) of
        #partner{all_attr = Attr} ->
            attr_data:get_attr_val(Attr, Atom);
        _ -> 0
    end.

%% @doc 道具消耗自动补足转换 返回{消耗的道具列表，需要市场购买的道具列表}（技能打书/英雄突破/神器重铸）
-spec expend_to_market(#role{}, list()) -> {ItmeList :: list(), MarketList :: list()}.
expend_to_market(Role, Expend) ->
    Fun =
        fun({IdT, NumT}, {Acc1, Acc2}) ->
            case item_data:get(IdT) of
                #item_base{id = Bid} when ?item_is_assets(Bid) ->
                    {[{IdT, NumT}|Acc1], Acc2};
                #item_base{gain_type = GainType} ->
                    {NewItems, MarketItems} = to_expend_to_market(Role, GainType, IdT, NumT),
                    {NewItems ++ Acc1, MarketItems ++ Acc2};
                _ ->
                    {[{IdT, NumT}|Acc1], Acc2}
            end
        end,
    lists:foldl(Fun, {[], []}, Expend).
to_expend_to_market(Role, Type, ItemId, ItemNum) ->
    Bag =
        case Type of
            ?item_gain_type_to_bag -> Role#role.p_bag;
            _ -> Role#role.p_eqm
        end,
    {_, Count} = package:count(by_base_id, ItemId, Bag),
    case package:count(by_base_id, ItemId, Bag) of
        {_, Count} when Count == 0 ->
            {[], [{ItemId, ItemNum}]};
        {_, Count} when ItemNum =< Count ->
            {[{ItemId, ItemNum}], []};
        _ ->
            {[{ItemId, Count}], [{ItemId, ItemNum - Count}]}
    end.

%% @doc 属性转换为客户端格式
-spec to_cli(list()) -> list().
to_cli(AttrList) ->
    [{attr_data:atom_to_int(AttrType), Val} || {AttrType, Val} <- AttrList].

%% @doc 计算装备评分
-spec get_eqm_score(list()) -> pos_integer().
get_eqm_score(MainAttrTemp) ->
    Fun = fun({Attr, Num}, Acc) ->
                  Score = util:ceil(partner_eqm_data:get_addition_attr_score(Attr) * Num/1000),
                  Score + Acc
          end,
    lists:foldl(Fun, 0, MainAttrTemp).

%% @doc 判断英雄相关功能是否开启
-spec check_open(atom(), #role{}) -> false | true.
check_open(Atom = enchant, Role) ->
    LimitId = get_check_open_limit_id(Atom),
    case dungeon:get_dun(Role, LimitId) of
        {ok, #dungeon{status = ?dun_status_finish}} ->
            true;
        _ ->
            case dungeon_data:get(LimitId) of
                #dungeon_data{name = Name} ->
                    Msg = get_check_open_msg(Atom, Name),
                    {false, Msg};
                _ ->
                    {false, ?T("开启限制条件配置出错")}
            end
    end;
check_open(Atom, Role) ->
    OpenCond = get_check_open_limit_id(Atom),
    case role_misc:check_open_cond(OpenCond, Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            true
    end.
get_check_open_msg(enchant, Name) -> util:fbin(?T("精炼需通关~ts解锁"), [Name]);
get_check_open_msg(star_up, Name) -> util:fbin(?T("升星需通关~ts解锁"), [Name]);
get_check_open_msg(skill, Name) -> util:fbin(?T("技能学习需通关~ts解锁"), [Name]);
get_check_open_msg(star, Name) -> util:fbin(?T("星命需通关~ts解锁"), [Name]);
get_check_open_msg(_, _Name) -> ?T("参数错误").
get_check_open_limit_id(enchant) -> ?partner_open_enchant;
get_check_open_limit_id(star_up) -> ?partner_open_star_up;
get_check_open_limit_id(skill) -> ?partner_open_skill;
get_check_open_limit_id(star) -> ?partner_open_star;
get_check_open_limit_id(_) -> 0.

%% @doc 伙伴属性改变后调用 判断伙伴是否在助阵 要重新计算剧情阵位的伙伴属性
-spec ref_formation_attr(#role{}, pos_integer()) -> #role{}.
ref_formation_attr(Role, 0) ->
    do_ref_formation_attr(Role);
ref_formation_attr(Role, Id) ->
    FieldIds = partner_field_lib:get_field_partners(Role),
    case lists:member(Id, FieldIds) of
        false -> Role;
        _ -> do_ref_formation_attr(Role)
    end.
do_ref_formation_attr(Role) ->
    FormationIds = formation_lib:list_partners(Role),
    {NewRole2, _} = ref_partner_by_type2(Role, [], FormationIds),
    NewRole2.

%% @doc 重新计算所有阵型的伙伴
-spec ref_partner_by_camp(#role{}, list(), list()) -> #role{}.
ref_partner_by_camp(Role, RefType, OtherList) ->
    {NewRole, DoList} = ref_partner_by_camp2(Role, RefType, OtherList),
    %% 助阵的伙伴属性改变后 重新计算剧情阵位的伙伴属性
    FieldIds = partner_field_lib:get_field_partners(NewRole),
    case  [X||X<-FieldIds,Y<-DoList,X=:=Y] of
        [] -> NewRole;
        _ ->
            do_ref_formation_attr(NewRole)
    end.
ref_partner_by_camp2(Role = #role{partner_bag = PartnerBag  = #partner_bag{partner_list = List}}, RefType, OtherList) ->
    RefPaetnerIds =
        case lists:member(0, RefType) of
            true ->
                [IdT||#partner{id = IdT}<-List];
            _ ->
                [IdT2||#partner{id = IdT2, camp_type = Type}<-List, lists:member(Type, RefType)] ++ OtherList
        end,
    Fun =
        fun(P = #partner{id = Id}, {Acc1, Acc2}) ->
            case lists:member(Id, RefPaetnerIds) of
                true ->
                    NewP = calc_attr(Role, P),
                    {[NewP|Acc1], [NewP|Acc2]};
                _ ->
                    {[P|Acc1], Acc2}
            end
        end,
    {NewPartnerList, RefPartners} = lists:foldl(Fun, {[], []}, List),
    partner:push_ref_partners(Role, RefPartners),
    NewRole = Role#role{partner_bag = PartnerBag#partner_bag{partner_list = NewPartnerList}},
%%    formation_lib:push_ref_power(NewRole),
    {NewRole, RefPaetnerIds}.

%% @doc 重新计算所有类型的伙伴
-spec ref_partner_by_type(#role{}, list(), list()) -> #role{}.
ref_partner_by_type(Role, RefType, OtherList) ->
    {NewRole, DoList} = ref_partner_by_type2(Role, RefType, OtherList),
    %% 助阵的伙伴属性改变后 重新计算剧情阵位的伙伴属性
    FieldIds = partner_field_lib:get_field_partners(NewRole),
    case  [X||X<-FieldIds,Y<-DoList,X=:=Y] of
        [] -> NewRole;
        _ ->
            do_ref_formation_attr(NewRole)
    end.
ref_partner_by_type2(Role = #role{partner_bag = PartnerBag  = #partner_bag{partner_list = List}}, RefType, OtherList) ->
    RefPaetnerIds =
        case lists:member(0, RefType) of
            true ->
                [IdT||#partner{id = IdT}<-List];
            _ ->
                [IdT2||#partner{id = IdT2, type = Type}<-List, lists:member(Type, RefType)] ++ OtherList
        end,
    Fun =
        fun(P = #partner{id = Id}, {Acc1, Acc2}) ->
            case lists:member(Id, RefPaetnerIds) of
                true ->
                    NewP = calc_attr(Role, P),
                    {[NewP|Acc1], [NewP|Acc2]};
                _ ->
                    {[P|Acc1], Acc2}
            end
        end,
    {NewPartnerList, RefPartners} = lists:foldl(Fun, {[], []}, List),
    partner:push_ref_partners(Role, RefPartners),
    NewRole = Role#role{partner_bag = PartnerBag#partner_bag{partner_list = NewPartnerList}},
%%    formation_lib:push_ref_power(NewRole),
    {NewRole, RefPaetnerIds}.

%% @doc 加入助阵属性计算属性值
-spec calc_attr_add_field(#role{}, #partner{}) -> non_neg_integer().
calc_attr_add_field(Role, P = #partner{id = Id, base_attr = BaseAttr, all_attr = AllAttr0}) ->
    %% 助阵属性加成
    FormationIds = formation_lib:list_partners(Role),
    case lists:member(Id, FormationIds) of
        false ->
            FieldAttrs = partner_field_lib:get_field_attr(Role),
            FieldAttr2 = field_attr(Role, BaseAttr, FieldAttrs),
            AllAttr = attr_data:mix_attr_and_attr(AllAttr0, FieldAttr2),
            P#partner{all_attr = AllAttr};
        _ ->
            P
    end.

%% @doc 计算联盟技能加成的属性
-spec gen_guild_skill_attr(#role{}, #partner{}) -> {#attr{}, #attr{}}.
gen_guild_skill_attr(Role, P = #partner{bid = Bid, lev = Lev, star = Star, star_step = StarStep, break_skills = BreakSkills, break_lev = BreakLev, type = Type}) ->
    %% 基本属性
    InitAttr = partner_data:get_attr(Bid),
    {BaseAttrT, _} = lev_attr_addition(InitAttr, Lev, Bid, Star, StarStep, BreakLev, Type),
    BreakAttr = partner_data:get_break_attr({Type, BreakLev}),
    BreakAttr2 = break_attr(Role, BaseAttrT, BreakAttr),
    BaseAttr = attr_data:mix_attr_and_attr(BaseAttrT, BreakAttr2),

    Skills = get_partner_skills(P),

    %% 加成属性
    AllSkills = Skills ++ [SkillIdTemp||{_, SkillIdTemp}<-BreakSkills, SkillIdTemp>0],
    SkillPower = skill_lib:skill_power(AllSkills),
    {BaseAttr, guild_skill:calc_attr(Role, P, BaseAttr), SkillPower}.

%% @doc 计算英雄的属性 不处理变强数据
-spec calc_attr_n(#role{}, #partner{}) -> #partner{}.
calc_attr_n(Role, PartnerT) ->
    Partner = PartnerT#partner{skills = get_partner_skills1(PartnerT)},
    {BaseAttr, AllAttr, SetSkills, GroupAttr} = gen_attr(Role, Partner),
    P1 = Partner#partner{base_attr = BaseAttr, all_attr = AllAttr, group_attr = GroupAttr, set_skills = SetSkills},
    calc_power(P1).

%% @doc 更新英雄最强数据
-spec ref_partner_stronger(#role{}) -> #role{}.
ref_partner_stronger(Role) ->
    FormationIds = formation_lib:list_partners(Role),
    ref_partner_stronger2(Role, FormationIds).
ref_partner_stronger2(Role, []) ->
    Role;
ref_partner_stronger2(Role = #role{partner_bag = PB = #partner_bag{partner_list = List}}, [Id | FormationIds]) ->
    case lists:keyfind(Id, #partner.id, List) of
        false ->
            ref_partner_stronger2(Role, FormationIds);
        P ->
%%            Scores = stronger_lib:calc_score(Role, P),
            P2 = P#partner{},
%%            stronger_mgr:check_first_partner(P2),
            NewList = lists:keystore(Id, #partner.id, List, P2),
            NewRole = Role#role{partner_bag = PB#partner_bag{partner_list = NewList}},
            ref_partner_stronger2(NewRole, FormationIds)
    end.

%% @doc 计算英雄的属性
-spec calc_all_attr_no_push(#role{}) -> #partner{}.
calc_all_attr_no_push(Role = #role{partner_bag = PartnersBag = #partner_bag{partner_list = L}}) ->
    NewL = [partner_lib:calc_attr(Role, P) || P <- L],
    Role#role{partner_bag = PartnersBag#partner_bag{partner_list = NewL}}.

%% @doc 计算英雄的属性
-spec calc_attr(#role{}, #partner{}) -> #partner{}.
calc_attr(Role, PartnerT = #partner{bid = Bid, break_lev = BreakLev, lev = Lev, star = Star, dower_skill = DowerSkill}) ->
    %% @todo 在这里同步一下职业和阵营，策划会有这方面的改动，在登录时会调用到这里，所有直接在这里同步一下 lfl 2019-12-10
    %% @todo 处理13星回退残留3号位的天赋技能问题 lfl 2020-3-12
    NewDowerSkill = case Star < 13 of
                        true ->
                            lists:keydelete(3, 1, DowerSkill);
                        _ ->
                            DowerSkill
                    end,
    #partner_base_data{type = Type, camp_type = CampType} = partner_data:get_base(Bid),
    Partner = PartnerT#partner{type = Type, camp_type = CampType, skills = get_partner_skills1(PartnerT), dower_skill = NewDowerSkill},
    {BaseAttr, AllAttr, SetSkills, GroupAttr} = gen_attr(Role, Partner),
    P1 = Partner#partner{base_attr = BaseAttr, all_attr = AllAttr, group_attr = GroupAttr, set_skills = SetSkills, lev = max(Lev, BreakLev * 10)},
    Scores = stronger_lib:calc_score(Role, P1),
    P2 = P1#partner{score_lists = Scores},
    stronger_mgr:check_first_partner(P2),
    put(partner_attr_update, ?true),
    calc_power(P2).

%% 属性计算
%% 1: 基础属性+成长属性 得到属性1
%% 2: 属性1受到天赋属性加成 通过属性1计算天赋技能加成后的属性2
%% 3: 通过属性2计算出加成了 装备固定值加成+进阶固定值加成+升星固定值加成 的属性3
%% 4: 通过属性3计算 套装百分比加成+联盟技能百分比加成+神器百分比加成+神器天赋百分比加成
-spec gen_attr(#role{}, #partner{}) -> {#attr{}, #attr{}, list(), #group_attr{}}.
gen_attr(Role = #role{misc = #role_misc{gm_attr = GmAttr}}, P = #partner{bid = Bid, dower_skill = DowetSkills, type = Type, lev = Lev, break_skills = BreakSkills, awaken_skills = AwakenSkills, break_lev = BreakLev, star = Star, star_step = StarStep, eqm = Eqm, camp_type = CampType, holy_eqm = HolyEqm}) ->
    InitAttr = partner_data:get_attr(Bid),
    %% 操作1: 基本属性
    {BaseAttr1, GroupAttr} = lev_attr_addition(InitAttr, Lev, Bid, Star, StarStep, BreakLev, Type),

    %% 操作2
    Skills2 = get_partner_skills(P),
    SkillAttr = skill_lib:skill_attrs(Lev, do_remove_skills(Skills2)),
    {ok, #attr_calc{attr = AttrAdd, ratio = Ratio}} = attr_data:do_sub_list(SkillAttr, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
    BaseAttrT1 = attr_data:mix_attr_and_attr(BaseAttr1, AttrAdd),
    BaseAttrT2 = attr_data:mix_attr_and_ratio(BaseAttrT1, Ratio),
    BaseAttr2 = attr_data:mix_attr_and_attr(BaseAttrT1, BaseAttrT2),

    #partner_base_data{break_id = BreakId} = partner_data:get_base(Bid),
    %% 操作3: 属性分离出百分比与固定值 固定属性加成到BaseAttr2
    %% 突破属性
    BreakAttr = partner_data:get_break_attr({Type, BreakId, BreakLev}),
    %% 升星属性
    PartnerStarAtt = partner_data:get_star_attr({Bid, Star}),
    Attr1 = merge(BreakAttr, PartnerStarAtt),
    %% 装备属性
    EqmAttrs = lists:flatten([EqmMain++EqmAttrT||#item{main_attr = EqmMain, attr = EqmAttrT}<-Eqm]),
    EqmSetAttr = partner_eqm:get_set_attr(P),
    Attr2 = merge(Attr1, EqmAttrs ++ EqmSetAttr),
    %% 神器属性
    ArtifactAttr = partner_artifact:get_artifact_attr(P),
    Attr3 = merge(Attr2, ArtifactAttr),
    %% 圣器加成属性
%%    HallowsAttr = hallows:get_hallows_attr(Role, Type),
%%    Attr4 = merge(Attr3, HallowsAttr),
    %% 联盟技能加成属性
    GuildSkillAttr = guild_skill:calc_attr(Role, P),
    Attr5 = merge(Attr3, GuildSkillAttr),
    %% 联盟活跃加成属性
    GuildQuestAttr = guild_quest:calc_attr(Role),
    Attr6 = merge(Attr5, GuildQuestAttr),
    %% 技能加成属性
    ArtifactSkills = partner_artifact:get_artifact_skill(P),
    AllSkills = [SkillIdTemp||{_, SkillIdTemp}<-(BreakSkills ++ AwakenSkills ++ DowetSkills), SkillIdTemp>0] ++ ArtifactSkills,
    SkillAttr2 = skill_lib:skill_attrs(Lev, do_remove_skills(AllSkills)),
    Attr7 = merge(Attr6, SkillAttr2),
    %% 称号加成属性
    ProfileAttr = profile_attr:attr_list(Role),
    Attr8 = merge(Attr7, ProfileAttr),
    %% 圣物加属性
    HalidomAttr = halidom:calc_attr(Role, CampType),
    %% 神装加属性
    HolyEqmAttrs = lists:flatten([EqmMain ++ [{AttrIdT, ValT} || {Pos, AttrIdT, ValT} <- HolyExtEqmAttr, Pos < 100] ||#item{main_attr = EqmMain, holy_eqm_attr = HolyExtEqmAttr}<-HolyEqm]),
    {HolyEqmExtAttrs, HolyEqmSkills} = partner_holy_eqm:get_set_skill(P),
    Attr9 = merge(Attr8, HolyEqmAttrs ++ HolyEqmExtAttrs),
    %% 皮肤加属性
    SkinAttrs = partner_skin:calc_attr(Role, Bid),
    Attr10 = merge(Attr9, SkinAttrs),
    %% 共鸣石碑加属性
    ResonateAttrs = resonate_lib:get_attr(Role),
    %% 操作4: 计算总属性
    {ok, AttrCalc1} = attr_data:do_sub_list(Attr10, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
    {ok, AttrCalc2} = attr_data:do_sub_list(ResonateAttrs, ?attr_calc_val_no_ratio, ?attr_calc_val_no_ratio, AttrCalc1),
    {ok, #attr_calc{attr = AttrAdd2, attr_no_ratio = AttrNoRatio, ratio = Ratio2}} = attr_data:do_sub_list(HalidomAttr, ?attr_calc_val_no_ratio, ?attr_calc_val_no_ratio, AttrCalc2),
    AllAttr3 = attr_data:mix_attr_and_attr(BaseAttr2, AttrAdd2),
    AllAttr4 = attr_data:mix_attr_and_ratio(AllAttr3, Ratio2),
    AllAttr5 = attr_data:mix_attr_and_attr(AllAttr3, AllAttr4),
    AllAttr6 = attr_data:mix_attr_and_attr(AttrNoRatio, AllAttr5),

    AllAttr = attr_calc:apply_attr_in_combat(AllAttr6, GmAttr),

    %% 技能
    SetSkills = ArtifactSkills ++ [SkillIdTemp || {_, SkillIdTemp} <- DowetSkills, SkillIdTemp>0] ++ HolyEqmSkills,
    {lev_attr_ceil(AllAttr), AllAttr, SetSkills, GroupAttr}.

%% 显示神装属性加成
-spec show_holy_eqm_gen_attr(#role{}, #partner{}) -> {#attr{}, pos_integer()}.
show_holy_eqm_gen_attr(Role, P = #partner{bid = Bid, dower_skill = DowetSkills, type = Type, lev = Lev, break_skills = BreakSkills, awaken_skills = AwakenSkills, break_lev = BreakLev, star = Star, star_step = StarStep, eqm = Eqm, camp_type = CampType, holy_eqm = HolyEqm}) ->
    InitAttr = partner_data:get_attr(Bid),
    %% 操作1: 基本属性
    {BaseAttr1, _} = lev_attr_addition(InitAttr, Lev, Bid, Star, StarStep, BreakLev, Type),

    %% 操作2
    Skills2 = get_partner_skills(P),
    SkillAttr = skill_lib:skill_attrs(Lev, do_remove_skills(Skills2)),
    {ok, #attr_calc{attr = AttrAdd, ratio = Ratio}} = attr_data:do_sub_list(SkillAttr, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
    BaseAttrT1 = attr_data:mix_attr_and_attr(BaseAttr1, AttrAdd),
    BaseAttrT2 = attr_data:mix_attr_and_ratio(BaseAttrT1, Ratio),
    BaseAttr2 = attr_data:mix_attr_and_attr(BaseAttrT1, BaseAttrT2),

    #partner_base_data{break_id = BreakId} = partner_data:get_base(Bid),
    %% 操作3: 属性分离出百分比与固定值 固定属性加成到BaseAttr2
    %% 突破属性
    BreakAttr = partner_data:get_break_attr({Type, BreakId, BreakLev}),
    %% 升星属性
    PartnerStarAtt = partner_data:get_star_attr({Bid, Star}),
    Attr1 = merge(BreakAttr, PartnerStarAtt),
    %% 装备属性
    EqmAttrs = lists:flatten([EqmMain++EqmAttrT||#item{main_attr = EqmMain, attr = EqmAttrT}<-Eqm]),
    EqmSetAttr = partner_eqm:get_set_attr(P),
    Attr2 = merge(Attr1, EqmAttrs ++ EqmSetAttr),
    %% 神器属性
    ArtifactAttr = partner_artifact:get_artifact_attr(P),
    Attr3 = merge(Attr2, ArtifactAttr),
    %% 联盟技能加成属性
    GuildSkillAttr = guild_skill:calc_attr(Role, P),
    Attr5 = merge(Attr3, GuildSkillAttr),
    %% 联盟活跃加成属性
    GuildQuestAttr = guild_quest:calc_attr(Role),
    Attr6 = merge(Attr5, GuildQuestAttr),
    %% 技能加成属性
    ArtifactSkills = partner_artifact:get_artifact_skill(P),
    AllSkills = [SkillIdTemp||{_, SkillIdTemp}<-(BreakSkills ++ AwakenSkills ++ DowetSkills), SkillIdTemp>0] ++ ArtifactSkills,
    SkillAttr2 = skill_lib:skill_attrs(Lev, do_remove_skills(AllSkills)),
    Attr7 = merge(Attr6, SkillAttr2),
    %% 称号加成属性
    ProfileAttr = profile_attr:attr_list(Role),
    Attr8 = merge(Attr7, ProfileAttr),
    %% 圣物加属性
    _HalidomAttr = halidom:calc_attr(Role, CampType),
    %% 神装加属性
    HolyEqmAttrs = lists:flatten([EqmMain ++ [{AttrIdT, ValT} || {Pos, AttrIdT, ValT} <- HolyExtEqmAttr, Pos < 100] ||#item{main_attr = EqmMain, holy_eqm_attr = HolyExtEqmAttr}<-HolyEqm]),
    {HolyEqmExtAttrs, _} = partner_holy_eqm:get_set_skill(P),
    HolyEqmAllAttrs = HolyEqmAttrs ++ HolyEqmExtAttrs,
    Attr9 = Attr8,
    %% 操作4: 计算总属性
    {ok, #attr_calc{attr = AttrAdd2, ratio = Ratio2}} = attr_data:do_sub_list(Attr9, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
    AllAttr3 = attr_data:mix_attr_and_attr(BaseAttr2, AttrAdd2),

    {ok, #attr_calc{attr = AttrAdd3, ratio = Ratio3}} = attr_data:do_sub_list(HolyEqmAllAttrs, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
    HolyEqmAllAttr1 = attr_data:mix_attr_and_ratio(AttrAdd3, Ratio2), %% 神装固定属性被其他百分比属性加成
    HolyEqmAllAttr2 = attr_data:mix_attr_and_ratio(AllAttr3, Ratio3), %% 神装百分比属性对其他固定属性加成
    HolyEqmAllAttr3 = attr_data:mix_attr_and_ratio(AttrAdd3, Ratio3), %% 神装百分比属性对神装固定属性加成
    HolyEqmAllAttr4 = attr_data:mix_attr_and_attr(HolyEqmAllAttr1, HolyEqmAllAttr2),
    HolyEqmAllAttr5 = attr_data:mix_attr_and_attr(HolyEqmAllAttr3, HolyEqmAllAttr4),
    HolyEqmAllAttr = attr_data:mix_attr_and_attr(AttrAdd3, HolyEqmAllAttr5),
    Power = attr_data:partner_base_power(HolyEqmAllAttr) div 1000,

    {HolyEqmAllAttr, Power}.

merge([], L) ->
    L;
merge([{Attr,Num} | T], L) ->
    case [{B,N}||{B,N} <- L, B =:= Attr] of
        [I = {Attr,N} | _] ->
            merge(T, [{Attr,N+Num} | (L -- [I])]);
        _ ->
            merge(T, [{Attr,Num} | L])
    end.

%% 计算原属性战力值
-spec partner_base_power(#attr{}) -> pos_integer().
partner_base_power(Attr) ->
    attr_data:attr_atom2partner_power(atk                      ) * max(Attr#attr.atk - 0, 0) +
    attr_data:attr_atom2partner_power(def_p                    ) * max(Attr#attr.def_p - 0, 0) +
    attr_data:attr_atom2partner_power(def_s                    ) * max(Attr#attr.def_s - 0, 0) +
    attr_data:attr_atom2partner_power(hp_max                   ) * max(Attr#attr.hp_max - 0, 0) +
    attr_data:attr_atom2partner_power(speed                    ) * max(Attr#attr.speed - 0, 0) +
    attr_data:attr_atom2partner_power(def                      ) * max(Attr#attr.def - 0, 0) +
    attr_data:attr_atom2partner_power(hit_rate                 ) * max(Attr#attr.hit_rate - 0, 0) +
    attr_data:attr_atom2partner_power(dodge_rate               ) * max(Attr#attr.dodge_rate - 0, 0) +
    attr_data:attr_atom2partner_power(crit_rate                ) * max(Attr#attr.crit_rate - 0, 0) +
    attr_data:attr_atom2partner_power(crit_ratio               ) * max(Attr#attr.crit_ratio - 0, 0) +
    attr_data:attr_atom2partner_power(hit_magic                ) * max(Attr#attr.hit_magic - 0, 0) +
    attr_data:attr_atom2partner_power(dodge_magic              ) * max(Attr#attr.dodge_magic - 0, 0) +
    attr_data:attr_atom2partner_power(tenacity                 ) * max(Attr#attr.tenacity - 0, 0) +
    attr_data:attr_atom2partner_power(dam                      ) * max(Attr#attr.dam - 0, 0) +
    attr_data:attr_atom2partner_power(res                      ) * max(Attr#attr.res - 0, 0) +
    attr_data:attr_atom2partner_power(cure                     ) * max(Attr#attr.cure - 0, 0) +
    attr_data:attr_atom2partner_power(be_cure                  ) * max(Attr#attr.be_cure - 0, 0) +
    attr_data:attr_atom2partner_power(dam_p                    ) * max(Attr#attr.dam_p - 0, 0) +
    attr_data:attr_atom2partner_power(dam_s                    ) * max(Attr#attr.dam_s - 0, 0) +
    attr_data:attr_atom2partner_power(res_p                    ) * max(Attr#attr.res_p - 0, 0) +
    attr_data:attr_atom2partner_power(res_s                    ) * max(Attr#attr.res_s - 0, 0)
.

%% @doc 去除同组低级技能
do_remove_skills(Skills) ->
    Fun = fun(Id, ListT) ->
                  case skill_data:get_skill(Id) of
                      #skill_data{group = Group, level = Lev} ->
                          case lists:keyfind(Group, 1, ListT) of
                              false ->
                                  [{Group, Id, Lev}|ListT];
                              {Group, _OldId, OldLev} when Lev=<OldLev ->
                                  ListT;
                              _ ->
                                  lists:keystore(Group, 1, ListT, {Group, Id, Lev})
                          end;
                      _ ->
                          ListT
                  end
          end,
    SkillList = lists:foldl(Fun, [], Skills),
    [Id|| {_, Id, _} <- SkillList ].

%% @doc 计算战力
calc_power(Partner = #partner{power = OldPower,  break_skills = BreakSkills, all_attr = Attr, set_skills = SetSkillIds}) ->
    Power = attr_data:partner_base_power(Attr) div 1000,
    SkillIds = get_partner_skills(Partner),
    SkillPower = skill_lib:skill_power(SkillIds ++ SetSkillIds ++[SkillIdTemp||{_, SkillIdTemp}<-BreakSkills, SkillIdTemp>0] ),
    case OldPower =/= (Power + SkillPower) of
        true ->  put(rank_partner_power, ?true);
        _ -> skip
    end,
    Partner#partner{power = Power + SkillPower}.

%% 获取技能
get_partner_skills1(#partner{type = Type, bid = Bid, star = Star, break_lev = BreakLev}) ->
    #partner_base_data{break_id = BreakId} = partner_data:get_base(Bid),
    SkillNum = partner_data:get_skill_num({Type, BreakId, BreakLev}),
    Skills = partner_data:get_skills({Bid, Star}),
    CfgSkillS = get_partner_cfg_skill(Skills, SkillNum),
    CfgSkillS.
%%    [{SkillM, SkillId} || {SkillM, SkillId} <- Skills, SkillM =< SkillNum].
get_partner_skills(#partner{type = Type, bid = Bid, break_lev = BreakLev,skills = Skills}) ->
    #partner_base_data{break_id = BreakId} = partner_data:get_base(Bid),
    SkillNum = partner_data:get_skill_num({Type, BreakId, BreakLev}),
    SkillIdS = [SkillId || {SkillM, SkillId} <- Skills, SkillM =< SkillNum],
    SkillIdS.

get_partner_cfg_skill(Skills, SkillNum) ->
    lists:foldl(
        fun(SkillInfoS, Acc) ->
            case SkillInfoS of
                {SkillM, SkillId} when SkillM =< SkillNum, is_number(SkillId) ->
                    [{SkillM, SkillId} | Acc];
                {SkillM, SkillId, SkillId2} when SkillM =< SkillNum ->
                    [{SkillM, SkillId}, {SkillM, SkillId2} | Acc];
                {SkillM, SkillId, SkillId2, SkillId3} when SkillM =< SkillNum ->
                    [{SkillM, SkillId}, {SkillM, SkillId2}, {SkillM, SkillId3} | Acc];
                {SkillM, SkillId, SkillId2, SkillId3, SkillId4} when SkillM =< SkillNum ->
                    [{SkillM, SkillId}, {SkillM, SkillId2}, {SkillM, SkillId3}, {SkillM, SkillId4} | Acc];
                {SkillM, SkillId, SkillId2, SkillId3, SkillId4, SkillId5} when SkillM =< SkillNum ->
                    [{SkillM, SkillId}, {SkillM, SkillId2}, {SkillM, SkillId3}, {SkillM, SkillId4}, {SkillM, SkillId5} | Acc];
                {SkillM, SkillId, SkillId2, SkillId3, SkillId4, SkillId5, SkillId6} when SkillM =< SkillNum ->
                    [{SkillM, SkillId}, {SkillM, SkillId2}, {SkillM, SkillId3}, {SkillM, SkillId4}, {SkillM, SkillId5}, {SkillM, SkillId6} | Acc];
                {SkillM, SkillId, SkillId2, SkillId3, SkillId4, SkillId5, SkillId6, SkillId7} when SkillM =< SkillNum ->
                    [{SkillM, SkillId}, {SkillM, SkillId2}, {SkillM, SkillId3}, {SkillM, SkillId4}, {SkillM, SkillId5}, {SkillM, SkillId6}, {SkillM, SkillId7} | Acc];
                {SkillM, SkillId, SkillId2, SkillId3, SkillId4, SkillId5, SkillId6, SkillId7, SkillId8} when SkillM =< SkillNum ->
                    [{SkillM, SkillId}, {SkillM, SkillId2}, {SkillM, SkillId3}, {SkillM, SkillId4}, {SkillM, SkillId5}, {SkillM, SkillId6}, {SkillM, SkillId7}, {SkillM, SkillId8} | Acc];
                {SkillM, SkillId, SkillId2, SkillId3, SkillId4, SkillId5, SkillId6, SkillId7, SkillId8, SkillId9} when SkillM =< SkillNum ->
                    [{SkillM, SkillId}, {SkillM, SkillId2}, {SkillM, SkillId3}, {SkillM, SkillId4}, {SkillM, SkillId5}, {SkillM, SkillId6}, {SkillM, SkillId7}, {SkillM, SkillId8}, {SkillM, SkillId9} | Acc];
					
                {SkillM, SkillId, SkillId2, SkillId3, SkillId4, SkillId5, SkillId6, SkillId7, SkillId8, SkillId9, SkillId10} when SkillM =< SkillNum ->
                    [{SkillM, SkillId}, {SkillM, SkillId2}, {SkillM, SkillId3}, {SkillM, SkillId4}, {SkillM, SkillId5}, {SkillM, SkillId6}, {SkillM, SkillId7}, {SkillM, SkillId8}, {SkillM, SkillId9}, {SkillM, SkillId10} | Acc];
					
                {SkillM, SkillId, SkillId2, SkillId3, SkillId4, SkillId5, SkillId6, SkillId7, SkillId8, SkillId9, SkillId10, SkillId11} when SkillM =< SkillNum ->
                    [{SkillM, SkillId}, {SkillM, SkillId2}, {SkillM, SkillId3}, {SkillM, SkillId4}, {SkillM, SkillId5}, {SkillM, SkillId6}, {SkillM, SkillId7}, {SkillM, SkillId8}, {SkillM, SkillId9}, {SkillM, SkillId10}, {SkillM, SkillId11} | Acc];
					
					
					
                {SkillM, SkillIdS} when SkillM =< SkillNum, is_list(SkillIdS) ->
                    lists:foldl(fun(SKillId0, Acc0) -> [{SkillM, SKillId0} | Acc0] end, [], SkillIdS);
                _ -> Acc
            end
        end, [], Skills).

%% @doc 英雄稀有度名称
-spec rare_type_name(integer()) -> binary().
rare_type_name(?partner_rare_type_S) -> <<"S">>;
rare_type_name(?partner_rare_type_SS) -> <<"SS">>;
rare_type_name(_) -> <<"A">>.

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%% 
%% 属性计算
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% 计算等级属性加成
lev_attr_ceil(Attr = #attr{atk = Atk, def = Def, hp_max = HpMax, speed = Speed}) ->
    Attr#attr{atk = util:ceil(Atk), hp_max = util:ceil(HpMax), def = util:ceil(Def), speed = util:ceil(Speed)}.
lev_attr_addition(Attr = #attr{atk = Atk, def = Def, hp_max = HpMax, speed = Speed}, Lev, Bid, Star, StarStep, BreakLev, Type) ->
    GroupAttr = #group_attr{atk = AddAtk, hp_max = AddHp, def = AddDef, speed = SpeedDef} = get_group(Bid, Star, StarStep, BreakLev, Type),
    {Attr#attr{atk = Atk + Lev * AddAtk, hp_max = HpMax + Lev * AddHp, def = Def + Lev * AddDef, speed = Speed + Lev * SpeedDef}, GroupAttr}.
get_group(Bid, Star, _StarStep, BreakLev, Type) ->
    #partner_lev_data{add_hp = Hp, add_atk = Dps, add_def = Def, add_speed = Speed} = partner_data:get_lev_attr(Bid),
    #partner_base_data{break_id = BreakId} = partner_data:get_base(Bid),
    #partner_lev_data{add_hp = Hp1, add_atk = Dps1, add_def = Def1, add_speed = Speed1} = partner_data:get_star_group_attr({Bid, Star}),
    #partner_lev_data{add_hp = Hp2, add_atk = Dps2, add_def = Def2, add_speed = Speed2} = partner_data:get_break_group_attr({Type, BreakId, BreakLev}),
    #group_attr{
        atk = Dps*Dps1*Dps2*0.001*0.001*0.001
        ,hp_max = Hp*Hp1*Hp2*0.001*0.001*0.001
        ,def = Def*Def1*Def2*0.001*0.001*0.001
        ,speed = Speed*Speed1*Speed2*0.001*0.001*0.001
    }.

%% 突破属性加成
break_attr(_Role, BaseAttr, BreakAttr) ->
    {ok, #attr_calc{attr = AttrAdd, ratio = Ratio}} = attr_data:do_sub_list(BreakAttr, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
    Attr1 = attr_data:mix_attr_and_ratio(BaseAttr, Ratio),
    attr_data:mix_attr_and_attr(AttrAdd, Attr1).

%% 助阵属性加成
field_attr(_Role, BaseAttr, Attr) ->
    {ok, #attr_calc{attr = AttrAdd, ratio = Ratio}} = attr_data:do_sub_list(Attr, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
    Attr1 = attr_data:mix_attr_and_ratio(BaseAttr, Ratio),
    attr_data:mix_attr_and_attr(AttrAdd, Attr1).

%% @doc 转换战斗数据
-spec gen_fight_object(#role{}, #partner{}, pos_integer()) -> #fight_object{}.
gen_fight_object(Role, Partner, IsLeader)  ->
    gen_fight_object_role(Role, Partner, IsLeader, ?false).

%% @doc 角色生成英雄参战者
gen_fight_object_role(Role = #role{id = Rid, pid = Pid}, Partner, IsLeader, IsClone) ->
    ReplayExtData = role_view:to_attr_ext_data([guild_skill, halidom], Role, Partner, []),
    gen_fight_object_(Rid, Pid, Partner, IsLeader, Rid, IsClone, ReplayExtData).
%% @doc 机器人生成英雄参战者
gen_fight_object_robot(Robot = #role_robot{id = Rid}, Pid, Partner, IsLeader, OwnerId, IsClone) ->
    ReplayExtData = role_view:to_attr_ext_data([guild_skill, halidom], Robot, Partner, []),
    gen_fight_object_(Rid, Pid, Partner, IsLeader, OwnerId, IsClone, ReplayExtData).

%% Partner 是属于 RId的， OwnerId 是进战斗谁用的
gen_fight_object(RId, PId, Partner, IsLeader, OwnerId)  ->
    gen_fight_object_(RId, PId, Partner, IsLeader, OwnerId, ?false, []).

gen_fight_object(Robot = #role_robot{}, PId, Partner, IsLeader, OwnerId, IsClone)  ->
    gen_fight_object_robot(Robot, PId, Partner, IsLeader, OwnerId, IsClone);
gen_fight_object(RId, PId, Partner, IsLeader, OwnerId, IsClone)  ->
    gen_fight_object_(RId, PId, Partner, IsLeader, OwnerId, IsClone, []).


%% RId 和 OwnerId， 如果有好友英雄的话，RId是好友id
gen_fight_object_(RId, PId, Partner, _IsLeader, OwnerId, IsClone, ReplayExtData)  ->
    #partner{id = Id, bid = Bid, lev = Lev, base_attr = BaseAttr, all_attr = Attr, power = Power, name = Name, break_lev = BreakLev
        ,break_skills = BreakSkills, use_skin = UseSkin, set_skills = SetSkills, star = Star, quality = Quality, hidden_skills = HiddenSkills, end_time = EndTime, resonate_lev = ResonateLev} = Partner,
    Skills2 = get_partner_skills(Partner),
    #partner_base_data{other_skills = OtherSkills, type = Type, camp_type = CampType} = partner_data:get_base(Bid),
    AllSkillsT = SetSkills ++ Skills2 ++ [SkillIdTemp||{_, SkillIdTemp}<-BreakSkills, SkillIdTemp>0] ++ HiddenSkills,
    AllSkills = do_remove_skills(AllSkillsT),
    {ActiveSkillIds, PassiveSkillIds} = skill_lib:split_skills(AllSkills),
    ?DEBUG("gen fight object ~w, ~w, ~w, ~w,~w",[Bid, AllSkillsT, AllSkills, ActiveSkillIds, PassiveSkillIds]),
    SkillGroupsT = partner_data:get_skill_order({Bid, Star}),
    {ActiveSkills, SkillGroups} = skill_lib:transfer_skill(ActiveSkillIds ++ OtherSkills, PassiveSkillIds, SkillGroupsT),
    PassiveSkills = [skill_data:get_skill(TId) || TId <- PassiveSkillIds],
    SkillsOrder = lists:filtermap(fun(GroupId) ->
                    case lists:keyfind(GroupId, #skill_data.group, ActiveSkills) of
                        false -> {true, 0};
                        #skill_data{bid = SId} -> {true, SId}
                    end
                    end, SkillGroups),
    ExtraData = [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}, {?FIGHT_OBJECT_EXTRA_RESONATE, util:if_true(EndTime =/= 0, 1, 0)}, {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ResonateLev}],
    ItemFun = fun(L) -> [{attr_data:attr_atom2id(K), util:uceil(V*1000)}||{K, V}<-L] end,
    ItemFunBase = fun(L) -> [{attr_data:attr_atom2id(K), util:uceil(V)}||{K, V}<-L] end,
    NewReplayExtData = [{?partner_ext_use_skin, UseSkin},{?partner_ext_attr_hit_rate, Attr#attr.hit_rate}, {?parnter_ext_attr_dodge_rate, Attr#attr.dodge_rate}, {?partner_ext_attr_tenacity, Attr#attr.tenacity}
        , {?parnter_ext_attr_dam, Attr#attr.dam}, {?partner_ext_attr_res, Attr#attr.res}, {?parnter_ext_attr_cure, Attr#attr.cure}, {?parnter_ext_attr_be_cure, Attr#attr.be_cure}
        , {?partner_ext_attr_dam_p, Attr#attr.dam_p}, {?partner_ext_attr_dam_s, Attr#attr.dam_s}, {?partner_ext_attr_res_p, Attr#attr.res_p}, {?partner_ext_attr_res_s, Attr#attr.res_s}
        , {?partner_ext_resonate_lev, ResonateLev} | ReplayExtData],
    Artifacts = [{Item#item.id, Item#item.base_id, ArtPos, Item#item.enchant, ItemFun(Item#item.attr), ItemFun(Item#item.extra_attr), Item#item.extra} || {ArtPos, Item} <- Partner#partner.artifacts],
    HolyEqms = [{Item#item.id, Item#item.base_id, 100 + Item#item.type, Item#item.enchant, ItemFunBase(Item#item.attr), ItemFunBase([{KT, VT} ||{Pos, KT, VT} <- Item#item.holy_eqm_attr, Pos < 100]), Item#item.extra} || Item = #item{} <- Partner#partner.holy_eqm],
    Replay = #replay_partner{
        id = Id
        ,bid = Bid
        ,lev = Lev
        ,star = Star
        ,break_lev = BreakLev
        ,hp = Attr#attr.hp_max
        ,hp_max = Attr#attr.hp_max
        ,power = Power
        ,atk = Attr#attr.atk
        ,def = Attr#attr.def
        ,speed = Attr#attr.speed
        ,crit_rate = Attr#attr.crit_rate
        ,crit_ratio = Attr#attr.crit_ratio
        ,hit_magic = Attr#attr.hit_magic
        ,dodge_magic = Attr#attr.dodge_magic
        ,skills = Partner#partner.skills
        ,eqms = [{ItemId, ItemBid, ItemType} || #item{id = ItemId, base_id = ItemBid, type = ItemType} <- Partner#partner.eqm]
        ,artifacts = Artifacts ++ HolyEqms  %% 把神装的穿戴情况也加进了这里
        ,ext = NewReplayExtData
    },
    #fight_object{master_id = RId
        ,master_pid = PId
        ,object_type = ?FIGHT_TYPE_PARTNER
        ,object_bid = Bid
        ,object_id = Id
        ,lev = Lev
        ,init_attr = BaseAttr
        ,base_attr = Attr
        ,fight_attr = Attr
        ,hp = attr_data:get_attr_val(Attr, hp_max)
        ,hp_max = attr_data:get_attr_val(Attr, hp_max)
        ,object_name = Name
        ,active_skills = ActiveSkills
        ,passive_skills = PassiveSkills
        ,skill_order = SkillsOrder
        ,star = Star
        ,owner_id = OwnerId
        ,is_clone = IsClone
        ,quality = Quality
        ,initial_hp_max = attr_data:get_attr_val(Attr, hp_max)
        ,extra_data = ExtraData
        ,camp_type = CampType
        ,career = Type
        ,power = Power
        ,replay = Replay
    }.

%% 获取所有技能数据
get_all_skills(Partner = #partner{break_skills = BreakSkills, set_skills = SetSkills, hidden_skills = HiddenSkills}) ->
    Skills2 = get_partner_skills(Partner),
    AllSkillsT = Skills2 ++ [SkillIdTemp||{_, SkillIdTemp}<-BreakSkills, SkillIdTemp>0] ++ HiddenSkills++SetSkills,
    do_remove_skills(AllSkillsT).
