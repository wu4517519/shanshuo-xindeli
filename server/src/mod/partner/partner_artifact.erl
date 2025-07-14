%%----------------------------------------------------
%% "英雄神器"
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(partner_artifact).
-export([
    init/3
    ,dress/4
    ,drop/3
    ,get_artifact_skill/1
    ,get_artifact_attr/1
    ,artifact_ref/4
    ,push_artifact_ref_count/1
    ,artifact_ref_save/4
    ,artifact_decompound/2
    ,artifact_star_up/4
    ,add_star_artifact/3
    ,artifact_compound/3
    ,artifact_compound_lucky/1
    ,artifact_compound_lucky_award/1
    ,get_artifact_by_skills/2
    ,push_partner_artiface/2
]).
-export([
    gm_set_skill/5
    ,gm_test_refresh/5
]).
-include("common.hrl").
-include("role.hrl").
-include("item.hrl").
-include("partner.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("trigger.hrl").
-include("var.hrl").
-include("skill.hrl").
-include("personal_push.hrl").

-define(partner_artifact_attr_type, [init_attr, attr_ref_baodi, attr_ref]).

%% @doc gm处理直接给技能
gm_set_skill(Role = #role{p_bag = PBag}, Id, Skill1, Skill2, Attr) ->
    case package:fetch(?package_type_bag, Id, Role) of
        {ok, OldItem} ->
            NewItem = OldItem#item{attr = Attr, extra = [{?item_extra_artiface_skill_1, Skill1},{?item_extra_artiface_skill_2,Skill2}]},
            {ok, NewPackage, _} = package:fresh_item(OldItem, NewItem, PBag, Role),
            {ok, Role#role{p_bag = NewPackage}};
        _ ->
            {false, ?T("找不到该神器")}
    end.

%% @doc 获取所有指定技能的符文
-spec get_artifact_by_skills(#role{}, list()) -> list().
get_artifact_by_skills(#role{partner_bag = #partner_bag{partner_list = PL}, p_bag = #package{items = Items}}, Skills) ->
    Fun = fun(I = #item{extra = Extra}, Acc) ->
        Skill = get_skills(Extra),
        case [Id || Id <- Skills, not lists:member(Id, Skill)] of
            [] -> [I | Acc];
            _ ->Acc
        end
    end,
    L1 = lists:foldl(Fun, [], Items),
    Fun2 = fun(#partner{artifacts = Artifacts}, Acc) ->
        Temp = [I || {_, I = #item{extra = Extra}} <- Artifacts, [Id || Id <- Skills, not lists:member(Id, get_skills(Extra))] == []],
        Temp ++ Acc
    end,
    L2 = lists:foldl(Fun2, [], PL),
    L1 ++ L2.

%% @doc 神器初始化
-spec init(#item{}, atom(),atom()) -> #item{}.
init(Item = #item{base_id = BId, extra = Extra}, init_skill, init_attr) ->
    List = do_skill_rand(BId, init_skill),
    NewExtra = do_skills(Extra, List, ?item_extra_artiface_skill_all),
    NItem = Item#item{extra = NewExtra},
    AttrTypes = do_skill_rand(BId, init_attr),
    Attr = [{AttrType, partner_artifact_data:get_attr_val({BId, AttrType})}|| AttrType <- AttrTypes],
    NItem#item{attr = Attr};
init(Item = #item{base_id = BId, extra = Extra}, SkillType, AttrType) ->
    List = do_skill_rand(BId, SkillType),
    NewExtra = do_skills(Extra, List, ?item_extra_artiface_skill_ref),
    NItem = Item#item{extra = NewExtra},
    AttrTypes = do_skill_rand(BId, AttrType),
    Attr = [{AttrTypeT, partner_artifact_data:get_attr_val({BId, AttrTypeT})}|| AttrTypeT <- AttrTypes],
    NItem#item{extra_attr = Attr}.

%% 神器初始技能随机
do_skill_rand(BId, Type) ->
    IsLucky = util:get(partner_artifact_lucky_item_id, 0),
    case get_rand_list(BId, Type, IsLucky) of
        RandList = [_|_] ->
            {RandSkillIds, _} = util:rand_list(RandList, 2),
            do_skill_rand(RandSkillIds, [], Type);
        _ ->
            []
    end.
do_skill_rand([], L, _Type) -> L;
do_skill_rand([SkillRandId | RandSkillIds], L, Type) ->
    RandListT = get_rand_list2(SkillRandId, Type),
    RandListT2 = case lists:member(Type, ?partner_artifact_attr_type) of
        true -> RandListT;
        _ ->
            [{SkillIdT, Pro} || {SkillIdT, Pro} <- RandListT, not do_check_same_skill(SkillIdT, L)]
    end,
    IsLucky = util:get(partner_artifact_lucky_item_id, 0),
    RandList = add_lucky_pro(RandListT2, IsLucky),
    case util:rand_list(RandList, 2) of
        {SkillId, _} ->
            do_skill_rand(RandSkillIds, [SkillId | L], Type);
        _ ->
            do_skill_rand(RandSkillIds, L, Type)
    end.
do_check_same_skill(Id, List) ->
    Group = skill_lib:skill_group(Id),
    Groups = [skill_lib:skill_group(IdT) || IdT <- List],
    lists:member(Group, Groups).

add_lucky_pro(DoList, 1) ->
    AddProIds = tuple_to_list(partner_artifact_data:get_constant(lucky_artifact_skillids)),
    AddPro = partner_artifact_data:get_constant(lucky_artifact_add_pro), %% 幸运精灵可增加的权重
    AllLength = length(DoList),
    case [util:ceil(Weight * (AddPro - 1000) * 0.001) || {BidT, Weight} <- DoList, lists:member(BidT, AddProIds)] of
        Temp = [_|_] when AllLength > length(Temp)->
            AllAddPro = lists:sum(Temp),
            DelPro = util:ceil(AllAddPro/(AllLength - length(Temp))),
            Fun = fun({BidT, Weight}, Acc) ->
                case lists:member(BidT, AddProIds) of
                    true ->
                        NewData = {BidT, util:ceil(Weight * AddPro * 0.001)},
                        [NewData | Acc];
                    _ ->
                        NewData = {BidT, max(0, Weight - DelPro)},
                        [NewData | Acc]
                end
            end,
            DoList1 = lists:foldl(Fun, [], DoList),
            DoList1;
        _ ->
            DoList
    end;
add_lucky_pro(DoList, _) -> DoList.

%% 加载item附加参数
do_skills(Extra, [], []) -> Extra;
do_skills(Extra, [], [Num|NumList]) ->
    do_skills(lists:keydelete(Num, 1, Extra), [], NumList);
do_skills(Extra, _, []) -> Extra;
do_skills(Extra, [_|List], [0|NumList]) ->
    do_skills(Extra, List, NumList);
do_skills(Extra, [Id|List], [Num|NumList]) ->
    do_skills(lists:keystore(Num, 1, Extra, {Num, Id}), List, NumList).

get_rand_list(BId, skill_ref_baodi, 2) -> partner_artifact_data:get_skill_rand_info4(BId);
get_rand_list(BId, skill_ref, 2) -> partner_artifact_data:get_skill_rand_info4(BId);
get_rand_list(BId, init_skill, _) -> partner_artifact_data:get_skill_rand_info3(BId);
get_rand_list(BId, init_attr, _) -> partner_artifact_data:get_attr_rand_info3(BId);
get_rand_list(BId, skill_ref_baodi, _) -> partner_artifact_data:get_skill_rand_info2(BId);
get_rand_list(BId, attr_ref_baodi, _) -> partner_artifact_data:get_attr_rand_info2(BId);
get_rand_list(BId, skill_ref, _) -> partner_artifact_data:get_skill_rand_info1(BId);
get_rand_list(BId, attr_ref, _) -> partner_artifact_data:get_attr_rand_info1(BId);
get_rand_list(_BId, _, _) -> [].

get_rand_list2(RandId, Type) ->
    case lists:member(Type, ?partner_artifact_attr_type) of
        true ->
            partner_artifact_data:get_attr_rands(RandId);
        _ ->
            partner_artifact_data:get_skill_rands(RandId)
    end.

%% @doc 获取指定星级的神器
-spec add_star_artifact(#role{}, pos_integer(), pos_integer()) -> {false, binary()} | {ok, #role{}}.
add_star_artifact(Role, Star, {ArtifactId, Num}) ->
    case item:make(ArtifactId, 1, Num) of
        {ok, Items} ->
            NewItems = [Item#item{enchant = Star}||Item<-Items],
            NewItem2 = [init(NewItem, init_skill, init_attr) || NewItem <- NewItems],
            Loss = format:val_to_gain(NewItem2, artifact_compound_item_id),
            case role_gain:do(Role, Loss) of
                {ok, NRole} ->
                    log:log_gain(Loss, Role, NRole, ?log_artifact_add, util:fbin("获取指定星级的神器:bid:~w 星级~w 数量~w", [ArtifactId, Star, Num])),
                    {ok, NRole};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("生成物品错误")}
    end.

%% @doc 计算英雄神器属性
-spec get_artifact_attr(#partner{}) -> list().
get_artifact_attr(#partner{artifacts = Artifacts}) ->
    get_artifact_attr(Artifacts, []).
get_artifact_attr([], L) -> L;
get_artifact_attr([{_, 0}|Artifacts], L) ->
    get_artifact_attr(Artifacts, L);
get_artifact_attr([{_, #item{attr = Attr}}|Artifacts], L) ->
    get_artifact_attr(Artifacts, Attr ++ L).

%% @doc 计算英雄神器技能
-spec get_artifact_skill(#partner{}) -> list().
get_artifact_skill(#partner{artifacts = Artifacts}) ->
    get_artifact_skill(Artifacts, []).
get_artifact_skill([], L) ->
    [Id || Id <- L, Id > 0];
get_artifact_skill([{_, 0}|Artifacts], L) ->
    get_artifact_skill(Artifacts, L);
get_artifact_skill([{_, #item{extra = Extra}}|Artifacts], L) ->
    Skill = get_skills(Extra),
    get_artifact_skill(Artifacts, Skill ++ L).
get_skills(Extra) ->
    [SkillT || {Id, SkillT} <- Extra, SkillT > 0 andalso lists:member(Id, ?item_extra_artiface_skill_all)].
get_ref_skills(Extra) ->
    [SkillT || {Id, SkillT} <- Extra, SkillT > 0 andalso lists:member(Id, ?item_extra_artiface_skill_ref)].

%% @doc 神器升星
-spec artifact_star_up(#role{}, pos_integer(), pos_integer(), list()) -> {ok, #role{}} | {false, bitstring()}.
artifact_star_up(Role, 0, Id, ExpendIds) ->
    case check_args(Role, 0, Id, ExpendIds) of
        {false, Msg} -> {false, Msg};
        {ok, OldItem = #item{base_id = Bid, enchant = Enchant}, Expend} ->
            Loss = format:val_to_loss(Expend, artifact_star_up),
            Loss2 = [#loss{label = item_id, val = [{ItemId, 1}|| ItemId <- ExpendIds]}],
            case role_gain:do(Role, Loss ++ Loss2) of
                {ok, NRole = #role{p_bag = Package}} ->
                    NewItem = OldItem#item{enchant = Enchant+1},
                    NewItem2 = init(NewItem, init_skill, init_attr),
                    {ok, NewPackage, _} = package:fresh_item(OldItem, NewItem2, Package, NRole),
                    log:log_gain(Loss ++ Loss2, Role, NRole, ?log_artifact_ref, util:fbin("神器升星:神器ID:~w 神器BID:~w 消耗~w ", [Id, Bid, Expend])),
                    {ok, NRole#role{p_bag = NewPackage}};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end
    end;
artifact_star_up(Role = #role{partner_bag = PB = #partner_bag{partner_list = PList}}, PartnerId, Id, ExpendIds) ->
    case check_args(Role, PartnerId, Id, ExpendIds) of
        {false, Msg} -> {false, Msg};
        {ok, P = #partner{artifacts = Artifacts}, PosId, OldItem = #item{base_id = Bid, enchant = Enchant}, Expend} ->
            Loss = format:val_to_loss(Expend, artifact_star_up),
            Loss2 = [#loss{label = item_id, val = [{ItemId, 1}|| ItemId <- ExpendIds]}],
            case role_gain:do(Role, Loss ++ Loss2) of
                {ok, NRole} ->
                    NewItem = OldItem#item{enchant = Enchant+1},
                    NewItem2 = init(NewItem, init_skill, init_attr),
                    log:log_gain(Loss++Loss2, Role, NRole, ?log_artifact_ref, util:fbin("神器升星:伙伴ID:~w 神器ID:~w 神器BID:~w 消耗~w ", [PartnerId, Id, Bid, Expend])),
                    NewPT = P#partner{artifacts = lists:keystore(PosId, 1, Artifacts, {PosId, NewItem2})},
                    NewP = partner_lib:calc_attr(NRole, NewPT),
                    NewPB = PB#partner_bag{partner_list = lists:keystore(PartnerId, #partner.id, PList, NewP)},
                    NewRole0 = NRole#role{partner_bag = NewPB},
                    NewRole1 = partner_lib:ref_formation_attr(NewRole0, PartnerId),
                    NewRole = role_trigger:fire([#evt_partner_eqm{}, #evt_partner_artifact{}], NewRole1),
                    push_partner_artiface(NewRole, NewP),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end
    end.
check_args(Role, PartnerId, Id, Expends) ->
    case lists:member(Id, Expends) of
        true -> {false, ?T("要升星的神器不能用于消耗")};
        _ ->
            case get_artifact(Role, PartnerId, Id) of
                {ok, OldItem = #item{}} ->
                    case check_arg_item(OldItem, Expends, Role) of
                        {false, Msg} ->
                            {false, Msg};
                        {ok, OtherExpend} ->
                            {ok, OldItem, OtherExpend}
                    end;
                {ok, P, PosId, Item} ->
                    case check_arg_item(Item, Expends, Role) of
                        {false, Msg} ->
                            {false, Msg};
                        {ok, OtherExpend} ->
                            {ok, P, PosId, Item, OtherExpend}
                    end;
                _ ->
                    {false, ?T("没有该神器")}
            end
    end.
check_arg_item(#item{base_id = BaseId, enchant = Enchant}, Expends, Role) ->
    MaxEnchant = get_max_enchant(BaseId),
    case Enchant >= MaxEnchant of
        true -> {false, ?T("该神器已满星")};
        _ ->
            case partner_artifact_data:get_info({BaseId, Enchant}) of
                {_, _, _, NeedNum, OtherExpend} when length(Expends) == NeedNum ->
                    case check_args_expend(Role, BaseId, Expends) of
                        {false, Msg} ->
                            {false, Msg};
                        _ ->
                            {ok, OtherExpend}
                    end;
                _ ->
                    {false, ?T("消耗数量有误")}
            end
    end.

check_args_expend(_Role, _BaseId, []) -> true;
check_args_expend(Role, BaseId, [Id|Expends]) ->
    case package:fetch(?package_type_bag, Id, Role) of
        {ok, #item{base_id = BaseId}} ->
            check_args_expend(Role, BaseId, Expends);
        {ok, _} ->
            {false, ?T("消耗的神器中存在非同类的神器 不能升星")};
        _ ->
            {false, ?T("找不到要消耗的神器")}
    end.

get_max_enchant(10420) -> 4;
get_max_enchant(_) -> 6.

%%to_skill_ref_id(?item_extra_artiface_skill_1) -> ?item_extra_artiface_skill_ref_1;
%%to_skill_ref_id(?item_extra_artiface_skill_2) -> ?item_extra_artiface_skill_ref_2;
%%to_skill_ref_id(?item_extra_artiface_skill_3) -> ?item_extra_artiface_skill_ref_3.

%% @doc 神器重置
-spec artifact_ref(pos_integer(), #role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
artifact_ref(0, Role, Id, LuckItemId) ->
    case check_ref_age(Role, 0, Id) of
        {false, Mgs} ->
            {false, Mgs};
        {ok, OldItem = #item{base_id = BaseId}} ->
            CountList = var:get_var(Role, acc, ?var_rainbow_artifact_ref_count, []),
            RefCount = list_util:keyfind(BaseId, CountList, 0),
            AllLuckyIds = util:if_true(LuckItemId == 1, tuple_to_list(partner_artifact_data:get_constant(lucky_artifact_ids)), tuple_to_list(partner_artifact_data:get_constant(lucky_artifact_ids2))),
            IsLuckyItemId = lists:keymember(BaseId, 1, AllLuckyIds),
            case partner_artifact_data:get_info(BaseId) of
                {_RefExpend, SkillLimitCount, _AttrLimitCount} when (not IsLuckyItemId) andalso LuckItemId =/= 0 ->
                    {false, ?T("该符文重铸不能使用宝珠")};
                {_RefExpend, SkillLimitCount, _AttrLimitCount} when (RefCount+1) rem (SkillLimitCount+1) == 0 andalso LuckItemId =/= 0 ->
                    {false, ?T("当前不可使用幸运宝珠")};
                {RefExpendT, SkillLimitCount, AttrLimitCount} ->
                    RefExpend = case LuckItemId of
                                    1 ->
                                        LuckyNum = list_util:keyfind(BaseId, AllLuckyIds, 0),
                                        [{partner_artifact_data:get_constant(lucky_item_id), LuckyNum} | RefExpendT];
                                    2 ->
                                        LuckyNum = list_util:keyfind(BaseId, AllLuckyIds, 0),
                                        [{partner_artifact_data:get_constant(lucky_item_id2), LuckyNum} | RefExpendT];
                                    _ ->
                                        RefExpendT
                                end,
                    Loss = format:val_to_loss(RefExpend, artifact_ref),
                    case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                        {ok, NRole = #role{p_bag = Package}, _} ->
                            {NewItem, Extra, NRole1} = do_ref(NRole, OldItem, SkillLimitCount, AttrLimitCount),
                            {ok, NewPackage, _} = package:fresh_item(OldItem, NewItem, Package, NRole1),
                            log:log_gain(Loss, Role, NRole1, ?log_artifact_ref, util:fbin("神器重置:~w 消耗~w 数据:~w", [BaseId, RefExpend, Extra])),
                            Skills = get_ref_skills(Extra),
                            NRole2 = var:set_var(NRole1, other, ?var_other_artifact_ref_count, var:get_var(NRole1, other, ?var_other_artifact_ref_count, 0) + 1),
                            NRole3 = gift_trigger:fire(NRole2, rune_recoin_every, []),
                            NewRole = role_trigger:fire([#evt_artifact_recast{}, #evt_artifact_recast_skills{skills = Skills}], NRole3),
                            {ok, NewRole#role{p_bag = NewPackage}};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("参数错误1")}
            end
    end;
artifact_ref(PartnerId, Role = #role{partner_bag = PB = #partner_bag{partner_list = PL}}, Id, LuckItemId) ->
    case check_ref_age(Role, PartnerId, Id) of
        {false, Mgs} ->
            {false, Mgs};
        {ok, P = #partner{artifacts = Artifacts}, Pos, OldItem = #item{base_id = BaseId}} ->
            CountList = var:get_var(Role, acc, ?var_rainbow_artifact_ref_count, []),
            RefCount = list_util:keyfind(BaseId, CountList, 0),
%%            AllLuckyIds = tuple_to_list(partner_artifact_data:get_constant(lucky_artifact_ids)),
            AllLuckyIds = util:if_true(LuckItemId == 1, tuple_to_list(partner_artifact_data:get_constant(lucky_artifact_ids)), tuple_to_list(partner_artifact_data:get_constant(lucky_artifact_ids2))),
            IsLuckyItemId = lists:keymember(BaseId, 1, AllLuckyIds),
            case partner_artifact_data:get_info(BaseId) of
                {_RefExpend, SkillLimitCount, _AttrLimitCount} when (not IsLuckyItemId) andalso LuckItemId =/= 0 ->
                    {false, ?T("该符文重铸不能使用宝珠")};
                {_RefExpend, SkillLimitCount, _AttrLimitCount} when (RefCount+1) rem (SkillLimitCount+1) == 0 andalso LuckItemId =/= 0 ->
                    {false, ?T("当前不可使用幸运宝珠")};
                {RefExpendT, SkillLimitCount, AttrLimitCount} ->
                    RefExpend = case LuckItemId of
                                    1 ->
                                        LuckyNum = list_util:keyfind(BaseId, AllLuckyIds, 0),
                                        [{partner_artifact_data:get_constant(lucky_item_id), LuckyNum} | RefExpendT];
                                    2 ->
                                        LuckyNum = list_util:keyfind(BaseId, AllLuckyIds, 0),
                                        [{partner_artifact_data:get_constant(lucky_item_id2), LuckyNum} | RefExpendT];
                                    _ ->
                                        RefExpendT
                                end,
                    Loss = format:val_to_loss(RefExpend, artifact_ref),
                    case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                        {ok, NRole, _} ->
                            {NewItem, Extra, NRole1} = do_ref(NRole, OldItem, SkillLimitCount, AttrLimitCount),
                            NewArtifacts = lists:keystore(Pos, 1, Artifacts, {Pos, NewItem}),
                            NewP = P#partner{artifacts = NewArtifacts},
                            NewPL = lists:keystore(PartnerId, #partner.id, PL, NewP),
                            NewPB = PB#partner_bag{partner_list = NewPL},
                            log:log_gain(Loss, Role, NRole1, ?log_artifact_ref, util:fbin("神器重置:~w 消耗~w 数据:~w", [BaseId, RefExpend, Extra])),
                            NewRole = NRole1#role{partner_bag = NewPB},
                            push_partner_artiface(NewRole, NewP),
                            Skills = get_ref_skills(Extra),
                            NewRole2 = role_trigger:fire([#evt_artifact_recast{}, #evt_artifact_recast_skills{skills = Skills}], NewRole),
                            {ok, NewRole2};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("参数错误2")}
            end
    end.

do_ref(NRole, OldItem = #item{base_id = BaseId}, SkillLimitCount, AttrLimitCount) ->
    CountList = var:get_var(NRole, acc, ?var_rainbow_artifact_ref_count, []),
    RefCount = list_util:keyfind(BaseId, CountList, 0),
    SkillRefType = case is_integer(SkillLimitCount) of
                       true ->
                           util:if_true((RefCount+1) rem (SkillLimitCount+1) == 0, skill_ref_baodi, skill_ref);
                       _ ->
                           skill_ref
                   end,
    AttrRefType = case is_integer(AttrLimitCount) of
                      true ->
                          util:if_true((RefCount+1) rem (AttrLimitCount+1) == 0, attr_ref_baodi, attr_ref);
                      _ ->
                          attr_ref
                  end,
    NewItem = #item{extra = Extra} = init(OldItem, SkillRefType, AttrRefType),
    NewCountList = lists:keystore(BaseId, 1, CountList, {BaseId, RefCount+1}),
    NRole1 = var:set_var(NRole, acc, ?var_rainbow_artifact_ref_count, NewCountList),
    util:if_true(BaseId =:= 10454 orelse BaseId =:= 10455, push_artifact_ref_count(NRole1), skip), %%如果重铸彩虹或者闪烁符文会推送次数
    {NewItem, Extra, NRole1}.

%% @doc 推送重铸次数
-spec push_artifact_ref_count(#role{}) -> ok.
push_artifact_ref_count(Role) ->
    CountList = var:get_var(Role, acc, ?var_rainbow_artifact_ref_count, []),
    RainbowCount = list_util:keyfind(10454, CountList, 0),
    TwinkleCount = list_util:keyfind(10455, CountList, 0),
    {_, RainbowLimitCount, _} = partner_artifact_data:get_info(10454),
    {_, TwinkleLimitCount, _} = partner_artifact_data:get_info(10455),
    sys_conn:pack_send(11048, {[{1, RainbowCount rem (RainbowLimitCount+1), RainbowLimitCount}, {2, TwinkleCount rem (TwinkleLimitCount+1), TwinkleLimitCount}]}),
    ok.

%% @doc 神器保存重置技能
-spec artifact_ref_save(#role{}, pos_integer(), pos_integer(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
artifact_ref_save(Role = #role{p_bag = Package}, 0, Id, Type) ->
    case package:fetch(?package_type_bag, Id, Role) of
        {ok, OldItem} ->
            NewItem = do_ref_save(OldItem, Type),
            {ok, NewPackage, _} = package:fresh_item(OldItem, NewItem, Package, Role),
            {ok, Role#role{p_bag = NewPackage}};
        _ ->
            {false, ?T("找不到该神器")}
    end;
artifact_ref_save(Role = #role{partner_bag = PB = #partner_bag{partner_list = PL}}, PartnerId, Id, Type) ->
    case get_artifact(Role, PartnerId, Id) of
        {ok, P = #partner{artifacts = Artifacts}, Pos, Item} ->
            NewItem = do_ref_save(Item, Type),
            NewArtifacts = lists:keystore(Pos, 1, Artifacts, {Pos, NewItem}),
            NewP = partner_lib:calc_attr(Role, P#partner{artifacts = NewArtifacts}),
            NewPL = lists:keystore(PartnerId, #partner.id, PL, NewP),
            NewPB = PB#partner_bag{partner_list = NewPL},
            NewRole = Role#role{partner_bag = NewPB},
            NewRole1 = partner_lib:ref_formation_attr(NewRole, PartnerId),
            push_partner_artiface(NewRole1, NewP),
            {ok, NewRole1};
        _ ->
            {false, ?T("找不到该神器")}
    end.

do_ref_save(Item = #item{extra = Extra}, 0) ->
    NewExtra = lists:keydelete(?item_extra_artiface_skill_ref_1, 1, Extra),
    NewExtra2 = lists:keydelete(?item_extra_artiface_skill_ref_2, 1, NewExtra),
    NewExtra3 = lists:keydelete(?item_extra_artiface_skill_ref_3, 1, NewExtra2),
    Item#item{extra = NewExtra3, extra_attr = []};
do_ref_save(Item = #item{extra_attr = []}, _Type) ->
    Item;
do_ref_save(Item = #item{extra = Extra, extra_attr = Attr}, _Type) ->
    NewExtra = do_ref_save2(Extra, ?item_extra_artiface_skill_ref_1),
    NewExtra2 = do_ref_save2(NewExtra, ?item_extra_artiface_skill_ref_2),
    NewExtra3 = do_ref_save2(NewExtra2, ?item_extra_artiface_skill_ref_3),
    Item#item{extra = NewExtra3, attr = Attr, extra_attr = []}.
do_ref_save2(Extra, Num) ->
    RefNum = get_ref_num(Num),
    case lists:keytake(Num, 1, Extra) of
        false ->
            lists:keydelete(RefNum, 1, Extra);
        {value, {_, Id}, Others} ->
            lists:keystore(RefNum, 1, Others, {RefNum, Id})
    end.

get_ref_num(?item_extra_artiface_skill_ref_1) -> ?item_extra_artiface_skill_1;
get_ref_num(?item_extra_artiface_skill_ref_2) -> ?item_extra_artiface_skill_2;
get_ref_num(?item_extra_artiface_skill_ref_3) -> ?item_extra_artiface_skill_3;
get_ref_num(_) -> 99999.

%% 通知客户端英雄神器变更 属性变化
push_partner_artiface(Role, #partner{id = Id, power = Power, all_attr = Attr, artifacts = Artifacts}) ->
    CliArtifacts = [{Pos, item_lib:to_cli_items3(Items)}||{Pos, Items}<-Artifacts],
    role:pack_send(Role, 11031, {Id, Power, Attr, CliArtifacts}),
    ok.

%% @doc 神器穿戴
-spec dress(#role{}, pos_integer(), pos_integer(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
dress(Role = #role{partner_bag = PB = #partner_bag{partner_list = PList}}, PartnerId, PosId, ArtifactId) ->
    case can_dress(Role, PartnerId, PosId, ArtifactId) of
        {false, Msg} ->
            {false, Msg};
        {ok, Item = #item{base_id = ItemBid}, P = #partner{bid = PartnerBid, artifacts = Artifacts}} ->
            OldItem =
            case lists:keyfind(PosId, 1, Artifacts) of
                {_, Temp} -> [Temp];
                _ -> []
            end,
            Loss = format:val_to_loss([{ArtifactId, 1}], artifact_compound_item_id),
%%            Gain = format:val_to_gain(OldItem, artifact_compound_item_id),
            Gain = [G#gain{flag = change}||G <- format:val_to_gain(OldItem, artifact_compound_item_id)],
            case role_gain:do(Role, Loss ++ Gain) of
                {ok, NRole} ->
                    log:log_gain(Loss ++ Gain, Role, NRole, ?log_artifact_dress, util:fbin("神器穿戴, 伙伴id:~w", [PartnerId])),
                    NewPT = P#partner{artifacts = lists:keystore(PosId, 1, Artifacts, {PosId, Item})},
                    NewP = partner_lib:calc_attr(NRole, NewPT),
                    NewPB = PB#partner_bag{partner_list = lists:keystore(PartnerId, #partner.id, PList, NewP)},
                    NewRole0 = NRole#role{partner_bag = NewPB},
                    NewRole1 = partner_lib:ref_formation_attr(NewRole0, PartnerId),
                    push_partner_artiface(NewRole1, NewP),
                    NewRole2 = cystal_resonate:fire(NewRole1),
                    NewRole = role_trigger:fire([#evt_partner_eqm{}, #evt_partner_artifact{}, #r_evt_partner_eqpt_item{cache = #{item_bid => ItemBid, partner_bid => PartnerBid}}], NewRole2),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end
    end.
can_dress(Role, PartnerId, PosId, ArtifactId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        false ->
            {false, ?T("找不到该英雄")};
        P = #partner{star = Star, lev = Lev, artifacts = Artifacts} ->
            HasOldItem =
            case lists:keyfind(PosId, 1, Artifacts) of
                {_, _} -> true;
                _ -> false
            end,
            case get_artiface_need_star(PosId) of
                {false, Msg} -> {false, Msg};
                {star, NeedStar} when (NeedStar > Star) andalso HasOldItem == false ->
                    {false, ?T("星数不足，无法穿戴")};
                {lev, NeedLev} when NeedLev > Lev ->
                    {false, ?T("等级不足，无法穿戴")};
                _ ->
                    case package:fetch(?package_type_bag, ArtifactId, Role) of
                        {ok, I = #item{type = ?item_type_partner_artiface}} ->
                            {ok, I, P};
                        _ ->
                            {false, ?T("该神器不能穿戴到该位置")}
                    end
            end
    end.

%% @doc 神器卸下
-spec drop(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
drop(Role = #role{partner_bag = PB = #partner_bag{partner_list = PList}}, PartnerId, PosId) ->
    case can_drop(Role, PartnerId, PosId) of
        {false, Msg} ->
            {false, Msg};
        {ok, Item, P = #partner{artifacts = Artifacts}} ->
            Loss = [G#gain{flag = change}||G <-format:val_to_gain([Item], artifact_compound_item_id)],
            case role_gain:do(Role, Loss) of
                {ok, NRole} ->
                    log:log_gain(Loss, Role, NRole, ?log_artifact_drop, util:fbin("神器卸下, 伙伴id:~w", [PartnerId])),
                    NewPT = P#partner{artifacts = lists:keydelete(PosId, 1, Artifacts)},
                    NewP = partner_lib:calc_attr(NRole, NewPT),
                    NewPB = PB#partner_bag{partner_list = lists:keystore(PartnerId, #partner.id, PList, NewP)},
                    NewRole0 = NRole#role{partner_bag = NewPB},
                    NewRole1 = partner_lib:ref_formation_attr(NewRole0, PartnerId),
                    push_partner_artiface(NewRole1, NewP),
                    NewRole2 = cystal_resonate:fire(NewRole1),
                    NewRole = role_trigger:fire([#evt_partner_eqm{}, #evt_partner_artifact{}], NewRole2),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end
    end.
can_drop(Role, PartnerId, PosId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        P = #partner{artifacts = Artifacts} ->
            case lists:keyfind(PosId, 1, Artifacts) of
                {PosId, I = #item{}} ->
                    {ok, I, P};
                _ ->
                    {false, ?T("参数错误 找不到该神器")}
            end;
        _ ->
            {false, ?T("找不到该英雄")}
    end.

%% @doc 神器合成
-spec artifact_compound(#role{}, pos_integer(), list()) -> {ok, #role{}} | {false, binary()}.
artifact_compound(Role, ItemId, ExpendIds) ->
    case check_artifact_compound(Role, ItemId, ExpendIds) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            {Rate, LossAward, AddNum} =  partner_artifact_data:get_compound_need_info({ItemId, length(ExpendIds)}),
            OtherExpend = partner_artifact_data:get_compound_other_expend({ItemId, length(ExpendIds)}),
            Flag = util:rand_per_mille(Rate),
            Award = util:if_true(Flag, [{ItemId, 1}], LossAward),
            Loss = format:val_to_loss([{IdT, 1}||IdT<- ExpendIds], artifact_compound_item_id),
            Loss2 = format:val_to_loss(OtherExpend, item_base_id),
            Gain = format:val_to_gain(Award, artifact_compound),
            case role_gain:do_notice(Role, Loss ++ Loss2 ++ Gain) of
                {ok, NRole} ->
                    log:log_gain(Loss ++ Loss2 ++ Gain, Role, NRole, ?log_artifact_compose, util:fbin(?T("神器合成:bid:~w, 结果:~w"), [ItemId, Flag])),
                    Role1 =
                    case Flag of
                        true ->
                            role_trigger:fire([#evt_artifact_compose_quality{id = ItemId}], NRole);
                        _ ->
                            NewRoleT = var:add_var(NRole, other, ?var_other_partner_artifact_lucky, AddNum),
                            artifact_compound_lucky(NewRoleT),
                            role_trigger:fire([#evt_artifact_compose_quality{}], NewRoleT)
                    end,
                    Role2 = var:add_var(Role1, acc, ?var_artifact_compound, 1),
                    NewRole = role_trigger:fire([#evt_artifact_compose{}], Role2),
                    {ok, NewRole, Flag};
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                _ ->
                    {false, ?T("不能分解")}
            end
    end.

check_artifact_compound(#role{lev = Lev, p_bag = #package{items = Items}}, ItemId, ExpendIds) ->
    NeedLev = partner_artifact_data:get_com_limit_lev(ItemId),
    NeedItemId = lists:flatten(partner_artifact_data:get_compound_need_id(ItemId)),
    Fun = fun(Id) ->
          case lists:keyfind(Id, #item.id, Items) of
              #item{base_id = Bid} ->
                  lists:member(Bid, NeedItemId);
              _ ->
                  false
          end
    end,
    case lists:all(Fun, ExpendIds) of
        _ when Lev < NeedLev ->
            {false, ?T("等级不足")};
        true ->
            NeedNum = partner_artifact_data:get_compound_need_num(ItemId),
            Num = length(ExpendIds),
            case lists:member(Num, NeedNum) of
                true ->
                    true;
                _ ->
                    ?ERR("神器合成错误的消耗数量合成的id:~w  数量~w", [ItemId, Num]),
                    {false, ?T("至少需要放入2个同类符文")}
            end;
        _ ->
            {false, ?T("消耗道具错误")}
    end.

%% @doc 神器合成祝福值
-spec artifact_compound_lucky(#role{}) -> ok.
artifact_compound_lucky(Role) ->
    Val = var:get_var(Role, other, ?var_other_partner_artifact_lucky, 0),
    sys_conn:pack_send(11037, {Val}),
    ok.

%% @doc 领取神器合成祝福值奖励
-spec artifact_compound_lucky_award(#role{}) -> ok.
artifact_compound_lucky_award(Role) ->
    Val = var:get_var(Role, other, ?var_other_partner_artifact_lucky, 0),
    Expend = partner_artifact_data:get_constant(change_condition),
    case Val >= Expend of
        true ->
            Award = partner_artifact_data:get_constant(change_gift),
            Gain = format:val_to_gain(Award, artifact_compound_lucky_award),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?log_artifact_lucky_award, util:fbin(?T("领取神器合成祝福值奖励:~w"), [Val])),
                    NewRole = var:set_var(NRole, other, ?var_other_partner_artifact_lucky, Val - Expend),
                    artifact_compound_lucky(NewRole),
                    {ok, NewRole};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("祝福值不足")}
    end.

%% @doc 神器分解
-spec artifact_decompound(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
artifact_decompound(Role, Id) ->
    case package:fetch(?package_type_bag, Id, Role) of
        {ok, #item{base_id = Bid}} ->
            case partner_artifact_data:get_decompound_award(Bid) of
                L = [_|_] ->
                    Loss = [#loss{label = item_id, val = [{Id, 1}]}],
                    Gain = format:val_to_gain(L, artifact_decompound),
                    case role_gain:do_notice(Role, Loss ++ Gain) of
                        {ok, NRole} ->
                            log:log_gain(Loss ++ Gain, Role, NRole, ?log_artifact_decompose, util:fbin(?T("神器分解:bid:~w"), [Bid])),
                            {ok, NRole};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        _ ->
                            {false, ?T("不能分解")}
                    end;
                _ ->
                    {false, ?T("该物品不能分解")}
            end;
        _ ->
            {false, ?T("没有该奖励")}
    end.

%% 获取对应神器栏装备的神器bid
get_artiface_need_star(?partner_artifact_type_1) -> partner_data:get_constant(artifact_one);
get_artiface_need_star(?partner_artifact_type_2) -> partner_data:get_constant(artifact_two);
get_artiface_need_star(_) -> {false, ?T("该功能暂未开启")}.

%% 重铸参数判断
check_ref_age(Role, PartnerId, Id) ->
    case get_artifact(Role, PartnerId, Id) of
        {false , Msg} ->
            {false, Msg};
        {ok, Item} ->
            {ok, Item};
        {ok, P, PosId, Item} ->
            {ok, P, PosId, Item}
    end.

%% 查找神器
get_artifact(Role, 0, Id) ->
    case package:fetch(?package_type_bag, Id, Role) of
        {ok, OldItem} ->
            {ok, OldItem};
        _ ->
            {false, ?T("找不到该神器")}
    end;
get_artifact(Role, PartnerId, Id) ->
    case partner_lib:get_partner(Role, PartnerId) of
        P = #partner{artifacts = Artifacts} ->
            case [{Pos, I}||{Pos, I = #item{id = IdT}} <- Artifacts, IdT == Id] of
                [{PosId, Item = #item{}}|_] ->
                    {ok, P, PosId, Item};
                _ ->
                    {false, ?T("找不到该神器")}
            end;
        _ ->
            {false, ?T("未知的英雄")}
    end.

%% GM命令测试远航刷新
gm_test_refresh(Role, _IsLucky, _ItemBid, Num, Result) when Num =< 0->
    {Role, Result};
gm_test_refresh(Role = #role{p_bag = Package = #package{items = Items}}, IsLucky, ItemBid, Num, {Result, Count, Count2}) ->
    AllSkillIds = [700005 , 700015 , 700025 , 700035 , 700045 , 700055 , 700065 , 700075 , 700085 , 700095 , 700105 , 700115 , 700125 , 700135 , 700145 , 700155 , 700165 , 700175 , 700185 , 700195 , 700205 , 700215 , 700225 , 700235 , 700245 , 700255 , 700265 , 700275 , 700295 , 700305 , 700315 , 700325 , 750002 , 750102 , 750202 , 750402 , 700285 , 700365 , 700375 , 700385 , 700395 , 700405 , 700415 , 700425 , 700435 , 700445 , 700455],
    JPList = tuple_to_list(partner_artifact_data:get_constant(recast_tag)) ++ tuple_to_list(partner_artifact_data:get_constant(recast_power_tag)),
    case [I || I = #item{base_id = BidT} <- Items, BidT == ItemBid] of
        [OldItem | _]->
            CountList = var:get_var(Role, acc, ?var_rainbow_artifact_ref_count, []),
            RefCount = list_util:keyfind(ItemBid, CountList, 0),
            AllLuckyIds = tuple_to_list(partner_artifact_data:get_constant(lucky_artifact_ids)),
            IsLuckyItemId = lists:keymember(ItemBid, 1, AllLuckyIds),
            case partner_artifact_data:get_info(ItemBid) of
                {_RefExpend, SkillLimitCount, _AttrLimitCount} when (not IsLuckyItemId) andalso IsLucky =/= 0 ->
                    {false, ?T("该符文重铸不能使用宝珠")};
%%                {_RefExpend, SkillLimitCount, _AttrLimitCount} when (RefCount+1) rem (SkillLimitCount+1) == 0 andalso IsLucky =/= 0 ->
%%                    {false, ?T("当前不可使用幸运宝珠")};
                {_RefExpendT, SkillLimitCount, AttrLimitCount} ->
                    IsLucky2 = util:if_true((RefCount+1) rem (SkillLimitCount+1) == 0, 0, IsLucky),
                    put(partner_artifact_lucky_item_id, IsLucky2),
                    {NewItem, Extra, NRole1} = do_ref(Role, OldItem, SkillLimitCount, AttrLimitCount),
                    {ok, NewPackage, _} = package:fresh_item(OldItem, NewItem, Package, NRole1),
                    Skills = get_ref_skills(Extra),
                    Fun = fun(SkillId, BidL) ->
                        #skill_data{name = SkillName} = skill_data:get_skill(SkillId),
                        Num1 = case lists:keyfind(SkillId, 1, BidL) of
                                   {_, _, NumT} -> NumT;
                                   _ -> 0
                               end,
                        NewBidL = lists:keystore(SkillId, 1, BidL, {SkillId, SkillName, Num1 + 1}),
                        NewBidL
                    end,
                    NewResult = lists:foldl(Fun, Result, Skills),
                    NRole = NRole1#role{p_bag = NewPackage},

                    NewCount = case [SkillIdT || SkillIdT <- Skills, not lists:member(SkillIdT, AllSkillIds)]  of
                                   [] when length(Skills) >= 2 ->
                                       Count + 1;
                                   _ -> Count
                               end,
                    NewCount2 = case [SkillIdT || SkillIdT <- Skills, not lists:member(SkillIdT, JPList)]  of
                                   [] when length(Skills) >= 2 ->
                                       Count2 + 1;
                                   _ -> Count2
                               end,
                    erase(partner_artifact_lucky_item_id),
                    gm_test_refresh(NRole, IsLucky, ItemBid, Num - 1, {NewResult, NewCount, NewCount2})
            end;
        _ ->
            {false, ?T("背包中有该符文才能进行测试")}
    end.
