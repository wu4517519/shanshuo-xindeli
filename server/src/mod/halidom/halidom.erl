%%----------------------------------------------------
%% 圣物处理
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(halidom).
-export([
    init/0
    ,gm/2
    ,push/1
    ,calc_attr/2
    ,active/3
    ,uplev/2
    ,up_step/4
]).
-include("common.hrl").
-include("role.hrl").
-include("halidom.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("partner.hrl").

%% @doc 数据初始化
-spec init() -> #m_halidom{}.
init() ->
    #m_halidom{}.

%% @doc Gm接口
-spec gm(#role{}, tuple()) -> {ok, #role{}}.
gm(Role = #role{m_halidom = MHalidom = #m_halidom{list = List}}, {set_lev, Id, Lev}) ->
    case halidom_data:get(Id) of 
        #{} ->
            H = case lists:keyfind(Id, #halidom.id, List) of 
                    false -> #halidom{id = Id, lev = Lev};
                    H1 -> H1#halidom{lev = Lev} 
                end,
            Halidom = calc_halidom_attr(H),
            NewList = lists:keystore(Id, #halidom.id, List, Halidom),
            Role1 = Role#role{m_halidom = MHalidom#m_halidom{list = NewList}},
            NRole = partner_lib:ref_partner_by_camp(Role1, [Id], []),
            push_halidom(Halidom),
            {ok, NRole};
        _ ->
            {ok, Role}
    end;
gm(Role = #role{m_halidom = MHalidom = #m_halidom{list = List}}, {set_step, Id, Step}) ->
    case halidom_data:get(Id) of 
        #{} ->
            H = case lists:keyfind(Id, #halidom.id, List) of 
                    false -> #halidom{id = Id, step = Step};
                    H1 -> H1#halidom{step = Step} 
                end,
            Halidom = calc_halidom_attr(H),
            NewList = lists:keystore(Id, #halidom.id, List, Halidom),
            Role1 = Role#role{m_halidom = MHalidom#m_halidom{list = NewList}},
            NRole = partner_lib:ref_partner_by_camp(Role1, [Id], []),
            push_halidom(Halidom),
            {ok, NRole};
        _ ->
            {ok, Role}
    end;
gm(Role, _) ->
    {ok, Role}.

%% @doc 数据推送
-spec push(#role{}) -> ok.
push(#role{m_halidom = #m_halidom{list = List}}) ->
    CliL = [to_cli(I) || I <- List],
    sys_conn:pack_send(22200, {CliL}),
    ok.

%% @doc 推送指定圣物信息
-spec push_halidom(#halidom{}) -> ok.
push_halidom(Halidom) ->
    sys_conn:pack_send(22201, to_cli(Halidom)),
    ok.
to_cli(#halidom{id = Id, lev = Lev, exp = Exp, step = Step, all_attr = AllAttr}) ->
    AttrL = lists:reverse([{attr_data:attr_atom2id(AttrName), AttrVal} || {AttrName, AttrVal} <- AllAttr]),
    {Id, Lev, Exp, Step, AttrL}.

%% @doc 属性计算
-spec calc_attr(#role{}, pos_integer()) -> list().
calc_attr(#role{m_halidom = #m_halidom{list = List}}, Id) ->
    case lists:keyfind(Id, #halidom.id, List) of 
        false -> [];
        #halidom{all_attr = AllAttr} -> 
            #{attr_args := AttrArgs} = halidom_data:get(Id),
            do_calc_attr(AllAttr, AttrArgs, [])
    end.
do_calc_attr([], _, AttrL) ->
    AttrL;
do_calc_attr([{AttrName, Val} | T], AttrArgs, AttrL) ->
    case lists:keyfind(AttrName, 1, AttrArgs) of 
        {_, Arg} ->
            do_calc_attr(T, AttrArgs, [{AttrName, round(Val * Arg / 1000)} | AttrL]);
        _ ->
            do_calc_attr(T, AttrArgs, [{AttrName, Val} | AttrL])
    end.

%% @doc 计算圣物属性
calc_halidom_attr(Halidom = #halidom{id = Id, lev = Lev, step = Step, lev_num = LevNum}) ->
    LevData = halidom_data:get_lev({Id, Lev}),
    StepData = halidom_data:get_step({Id, Step}),
    LevExpAttr0 = maps:get(exp_attr, LevData, []),
    LevAttr = maps:get(attr, LevData, []),
    StepAttr = maps:get(fixed_attr, StepData, []),
    LevExpAttr = [{AttrName, round(Val * LevNum)} || {AttrName, Val} <- LevExpAttr0],
    AttrL1 = item_lib:merge(LevExpAttr, LevAttr),
    AttrL2 = item_lib:merge(StepAttr, AttrL1),
    DynamicAttr = maps:get(dynamic_attr, StepData, []),
    AllAttr = calc_dynamic_attr(DynamicAttr, AttrL2),
    Halidom#halidom{all_attr = AllAttr}.

calc_dynamic_attr([], AttrL) ->
    AttrL;
calc_dynamic_attr([{AttrNamePer, Per} | T], AttrL) ->
    AttrName = attr_calc:attr_per2name(AttrNamePer),
    case lists:keyfind(AttrName, 1, AttrL) of 
        {AttrName, Val} ->
            calc_dynamic_attr(T, lists:keyreplace(AttrName, 1, AttrL, {AttrName, Val + round(Val * Per / 1000)}));
        _ ->
            calc_dynamic_attr(T, AttrL)
    end.

%% @doc 激活处理
-spec active(#role{}, Id::pos_integer(), list()) -> {ok, #role{}} | {false, binary()}.
active(Role = #role{m_halidom = MHalidom = #m_halidom{list = List}}, Id, PList) ->
    case lists:keyfind(Id, #halidom.id, List) of 
        false ->
            case halidom_data:get(Id) of 
                #{loss := Loss} ->
                    case loss_partner(PList, Role, Loss, []) of 
                        {false, Reason} ->
                            {false, Reason};
                        {ok, Role1, LossPL} ->
                            {ok, AddLists, AddItems} = partner_decompose:partner_decompose_info(Role, PList, [], []),
                            AllItems = AddLists ++ AddItems,
                            GL = format:val_to_gain(AllItems, halidom),
                            case role_gain:do(Role1, GL) of 
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, Role2} ->
                                    Halidom = calc_halidom_attr(#halidom{id = Id}),
                                    Role3 = Role2#role{m_halidom = MHalidom#m_halidom{list = [Halidom | List]}},
                                    NRole = partner_lib:ref_partner_by_camp(Role3, [Id], []),
                                    notice:assets(GL),
                                    push_halidom(Halidom),
                                    PartnerIds = [{PId, BidT, LevT, StarT, BreakT}||#partner{id = PId, bid = BidT, star = StarT, lev = LevT, break_lev = BreakT}<- LossPL],
%%                                    log:save(custom, {NRole, <<"halidom_active">>, [{id,Id},{loss_partner,PartnerIds}]}),
                                    log:save(custom, {NRole, <<"halidom_active">>, [{id,Id}, {msg, util:fbin(?T("消耗英雄数据:~w"), [PartnerIds])}]}),
                                    sys_conn:pack_send(11006, {PList}),
                                    log:log_gain(GL, Role, NRole, ?LS("圣物激活"), util:fbin(?T("id:~w,消耗伙伴:~w"), [Id, PartnerIds])),
                                    ?DEBUG("~ts激活圣物:~w plist=~w all_items=~w", [Role#role.name, Id, PList, AllItems]),
                                    {ok, NRole}
                            end
                    end;
                _ ->
                    {false, ?T("配置数据不存在")}
            end;
        _ ->
            {false, ?T("圣物已激活")}
    end.

%% @doc 升级处理
-spec uplev(#role{}, Id::pos_integer()) -> {ok, #role{}} | {false, binary()}.
uplev(Role = #role{m_halidom = MHalidom = #m_halidom{list = List}}, Id) ->
    case lists:keyfind(Id, #halidom.id, List) of 
        false ->
            {false, ?T("圣物未激活")};
        Halidom = #halidom{lev = Lev, exp = Exp, lev_num = LevNum} ->
            case halidom_data:get_lev({Id, Lev}) of 
                #{loss := Loss, exp := AddExp, total_exp := TotalExp, exp_attr := ExpAttr} ->
                    GL = format:val_to_loss(Loss, holidom_up_lev),
                    case role_gain:do(Role, GL, #gain_loss_opts{need_notify_fail_item = true}) of
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1, _} ->
                            NewExp = Exp + AddExp,
                            Halidom1 = #halidom{lev = NewLev} = 
                            case NewExp >= TotalExp of 
                                true -> Halidom#halidom{lev = Lev + 1, exp = 0, lev_num = 0};
                                _ -> Halidom#halidom{exp = NewExp, lev_num = LevNum + 1} 
                            end,
                            NewHalidom = calc_halidom_attr(Halidom1),
                            push_halidom(NewHalidom),
                            case NewLev > Lev of 
                                true -> sys_conn:pack_send(22205, {Id});
                                _ ->
                                    #gain_loss_opts{split_str = SplitStr} = #gain_loss_opts{},
                                    Fun = fun({AttrId, Val}, Acc) ->
                                        Msg = util:fbin(?T("~ts+~w"), [attr_data:attr_atom2name(AttrId), Val]),
                                        case Acc of
                                            <<>> -> Msg;
                                            _ -> <<Acc/binary, SplitStr/binary, Msg/binary>>
                                        end
                                    end,
                                    PtnMsg = lists:foldl(Fun, <<>>, ExpAttr),
                                    notice:alert(PtnMsg),
                                    pass
                            end,
                            NewList = lists:keyreplace(Id, #halidom.id, List, NewHalidom),
                            Role2 = Role1#role{m_halidom = MHalidom#m_halidom{list = NewList}},
                            NRole = partner_lib:ref_partner_by_camp(Role2, [Id], []),
                            log:log_gain(GL, Role, NRole, ?LS("圣物升级"), util:fbin(?T("id:~w,等级:~w=>~w,经验:~w"), [Id, Lev, NewLev, NewExp])),
                            ?DEBUG("~ts升级圣物:~w lev~w", [Role#role.name, Id, Lev]),
                            {ok, NRole} 
                    end;
                _ ->
                    {false, ?T("已满级")}
            end
    end.

%% @doc 升星处理
-spec up_step(#role{}, Id::pos_integer(), list(), list()) -> {ok, #role{}} | {false, binary()}.
up_step(Role = #role{m_halidom = MHalidom = #m_halidom{list = List}}, Id, PList1, PList2) ->
    case lists:keyfind(Id, #halidom.id, List) of 
        false ->
            {false, ?T("圣物未激活")};
        Halidom = #halidom{step = Step} ->
            case halidom_data:get_step({Id, Step + 1}) of 
                Data = #{} ->
                    case check_conds(maps:get(conds, Data, []), Role, Halidom) of 
                        true ->
                            case loss_partner(PList1, Role, maps:get(loss_fixed, Data, []), []) of 
                                {false, Reason} ->
                                    {false, Reason};
                                {ok, Role1, LossPL1} ->
                                    case loss_partner(PList2, Role1, maps:get(loss_rand, Data, []), []) of 
                                        {false, Reason} ->
                                            {false, Reason};
                                        {ok, Role2, LossPL2} ->
                                            PList = PList1 ++ PList2,
                                            {ok, AddLists, AddItems} = partner_decompose:partner_decompose_info(Role, PList, [], []),
                                            AllItems = AddLists ++ AddItems,
                                            Loss = format:val_to_loss(maps:get(loss_items, Data, []), holiday_up_step),
                                            Gain = format:val_to_gain(AllItems, holiday_up_step),
                                            GL = Loss ++ Gain,
                                            case role_gain:do(Role2, GL, #gain_loss_opts{need_notify_fail_item = true}) of
                                                {false, #loss{msg = Msg}} ->
                                                    {false, Msg};
                                                {false, #gain{msg = Msg}} ->
                                                    {false, Msg};
                                                {ok, Role3, _} ->
                                                    NewHalidom = calc_halidom_attr(Halidom#halidom{step = Step + 1}),
                                                    NewList = lists:keyreplace(Id, #halidom.id, List, NewHalidom),
                                                    Role4 = Role3#role{m_halidom = MHalidom#m_halidom{list = NewList}},
                                                    NRole = partner_lib:ref_partner_by_camp(Role4, [Id], []),
                                                    LossPL = LossPL1 ++ LossPL2,
                                                    PartnerIds = [{PId, BidT, LevT, StarT, BreakT}||#partner{id = PId, bid = BidT, star = StarT, lev = LevT, break_lev = BreakT}<- LossPL],
                                                    log:log_gain(GL, Role, NRole, ?LS("圣物进阶"), util:fbin(?T("id:~w,阶:~w,消耗伙伴:~w"), [Id, Step + 1, PartnerIds])),
                                                    sys_conn:pack_send(11006, {PList}),
                                                    notice:assets(Gain),
                                                    push_halidom(NewHalidom),
                                                    ?DEBUG("~ts进阶圣物:~w step=~w plist=~w all_items=~w", [Role#role.name, Id, Step, PList, AllItems]),
                                                    {ok, NRole} 
                                            end
                                    end
                            end;
                        {false, Reason} ->
                            {false, Reason}
                    end;
                _ ->
                    {false, ?T("圣物已满阶")}
            end
    end.

%% @doc 判断开启条件 
check_conds([], _Role, _) ->
    true;
check_conds([{lev, NeedLev} | T], Role, Halidom = #halidom{lev = Lev}) ->
    case Lev >= NeedLev of 
        true ->
            check_conds(T, Role, Halidom);
        _ ->
            {false, ?T("圣物等级不足")}
    end.

%% @doc 扣除伙伴处理
loss_partner([], Role, Loss, LossPL) ->
    case check_partner(Loss, LossPL) of
        true ->
            NewRole = cystal_resonate:fire(Role),
            {ok, NewRole, LossPL};
        {false, Reason} ->
            {false, Reason}
    end;
loss_partner([Id | T], Role = #role{partner_bag = PartnerBag = #partner_bag{partner_list = Partners}}, Loss, LossPL) ->
    case lists:keyfind(Id, #partner.id, Partners) of 
        false ->
            {false, ?T("伙伴不存在")};
        #partner{end_time = EndTime} when EndTime =/= 0 ->
            {false, ?T("赋能英雄不能用作材料")};
        P = #partner{} ->
            case partner:check_formation_id(Role, [Id]) of
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    case partner:is_lock(Role, [Id], [?partner_lock_type_1, ?partner_lock_type_2]) of
                        {false, Msg} ->
                            {false, Msg};
                        _ ->
                            NewPartners = lists:keydelete(Id, #partner.id, Partners),
                            loss_partner(T, Role#role{partner_bag = PartnerBag#partner_bag{partner_list = NewPartners}}, Loss, [P | LossPL]) 
                    end
            end
    end.
check_partner([], []) ->
    true;
check_partner([], _) ->
    {false, ?T("伙伴数量对不上")};
check_partner([{Need, NeedStar, Num} | T], PL) ->
    L1 = [P || P = #partner{bid = Bid, star = Star, camp_type = CampType} <- PL, Star =:= NeedStar, (Need =:= 0 orelse Need =:= CampType orelse Need =:= Bid)],
    case length(L1) =:= Num of
        true ->
            check_partner(T, PL -- L1);
        _ ->
            ?DEBUG("num_err=~w ==~w", [{Need, NeedStar, Num}, [{Bid, Star, CampType} || #partner{bid = Bid, star = Star, camp_type = CampType} <- PL]]),
            {false, ?T("消耗数量有误")}
    end.
