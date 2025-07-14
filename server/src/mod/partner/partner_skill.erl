%%----------------------------------------------------
%% 伙伴天赋技能领悟
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(partner_skill).
-export([
    info/2
    ,learn/4
    ,lev_up/3
    ,forget/3
    ,get_de_compose_info/2
    ,get_all_skills/1
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("trigger.hrl").
-include("skill.hrl").

%% @doc 计算分解/升星消耗返还的材料
-spec get_de_compose_info(#partner{}, atom()) -> list().
get_de_compose_info(#partner{dower_skill = Skills}, Flag) ->
    get_de_compose_info(Skills, Flag, []).
get_de_compose_info([], _Flag, L) -> L;
get_de_compose_info([{Pos, SkillId} | Skills], Flag, L) ->
    Add = case Flag of
        partner_decompose -> partner_skill_data:get_decompose_award(SkillId);
        partner_rebirth -> partner_skill_data:get_decompose_award3(SkillId);
        partner_rollback when Pos == 2 -> partner_skill_data:get_decompose_award3(SkillId); %% 重生只返回2号位的
        partner_rollback when Pos == 3 -> partner_skill_data:get_decompose_award3(SkillId); %% 重生返回3号位的
        partner_rollback -> [];
        _ -> partner_skill_data:get_decompose_award2(SkillId)
    end,
    get_de_compose_info(Skills, Flag, item_lib:merge(L, Add)).

%% @doc 获取所有已学习的天赋技能
get_all_skills(#role{partner_bag = #partner_bag{partner_list = L}}) ->
    lists:flatten([[SkillId || {_, SkillId} <- Skills] || #partner{dower_skill = Skills} <- L]).

%% @doc 学习天赋技能
-spec info(#role{}, list()) -> {ok, #role{}} | {false, binary()}.
info(Role, PartnerIds) ->
    info(Role, PartnerIds, []).
info(_Role, [], L) -> L;
info(Role, [PartnerId | PartnerIds], L) ->
    case partner_lib:get_partner(Role, PartnerId) of
        #partner{dower_skill = Skills} ->
            info(Role, PartnerIds, [{PartnerId, Skills} | L]);
        _ ->
            info(Role, PartnerIds, [{PartnerId, []} | L])
    end.

%% @doc 学习天赋技能
-spec learn(#role{}, pos_integer(), pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
learn(Role, PartnerId, Pos, SkillId) ->
    case check_learn(Role, PartnerId, Pos, SkillId) of
        {false, Msg} ->
            {false, Msg};
        {ok, P = #partner{id = Id, bid = Bid, dower_skill = Skills}, Expend} ->
            Loss = format:val_to_loss(Expend, partner_skill_learn),
            case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                {ok, NRole = #role{partner_bag = PartnerBag = #partner_bag{partner_list = OldLists}}, _} ->
                    log:log_gain(Loss, Role, NRole, ?log_partner_skill_learn, util:fbin(?T("天赋学习,id:~wbid:~w位置:~w技能id:~w"), [Id, Bid, Pos, SkillId])),
                    NewDowerSkill = lists:keystore(Pos, 1, Skills, {Pos, SkillId}),
                    NewP = partner_lib:calc_attr(NRole, P#partner{dower_skill = NewDowerSkill}),
                    NewRole = NRole#role{partner_bag = PartnerBag#partner_bag{partner_list = lists:keyreplace(PartnerId, #partner.id, OldLists, NewP)}},
                    partner:push_ref_partner(NewRole, NewP),
                    NewRole3 = cystal_resonate:fire(NewRole),
                    NewRole2 = role_trigger:fire([#evt_partnerskill_learn{lev = 1}, #r_evt_first_partnerskill_learn{cache = #{partner_bid => Bid, lev => 1, skill_id => SkillId}}], NewRole3),
                    {ok, NewRole2, NewDowerSkill};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end
    end.
%%check_learn(Role, PartnerId, Pos, SkillId) when Pos == 3 ->  %% 觉醒天赋 每个职业是有指定的可学习的技能
%%    case check_arge(Role, PartnerId, Pos) of
%%        {ok, P = #partner{dower_skill = Skills}} ->
%%            case partner_skill_data:learn_expend(SkillId) of
%%                Expend when is_list(Expend) ->
%%                    case lists:keymember(Pos, 1, Skills) of
%%                        true ->
%%                            {false, ?T("该天赋位已学习技能，不能重复学习")};
%%                        _ ->
%%                            Group = skill_lib:skill_group(SkillId),
%%                            Groups = [skill_lib:skill_group(IdT) || {_, IdT} <- Skills],
%%                            case lists:member(Group, Groups) of
%%                                true ->
%%                                    {false, ?T("该英雄已学习同类技能")};
%%                                _ ->
%%                                    {ok, P, Expend}
%%                            end
%%                    end;
%%                _ ->
%%                    {false, ?T("没有该技能学习数据")}
%%            end;
%%        {false, Msg} ->
%%            {false, Msg}
%%    end;
check_learn(Role, PartnerId, Pos, SkillId) ->
    case check_arge(Role, PartnerId, Pos) of
        {ok, P = #partner{dower_skill = Skills}} ->
            case check_skill_career_type(P, Pos, SkillId) of
                true ->
                    case partner_skill_data:learn_expend(SkillId) of
                        Expend when is_list(Expend) ->
                            case lists:keymember(Pos, 1, Skills) of
                                true ->
                                    {false, ?T("该天赋位已学习技能，不能重复学习")};
                                _ ->
                                    Group = skill_lib:skill_group(SkillId),
                                    Groups = [skill_lib:skill_group(IdT) || {_, IdT} <- Skills],
                                    case lists:member(Group, Groups) of
                                        true ->
                                            {false, ?T("该英雄已学习同类技能")};
                                        _ ->
                                            {ok, P, Expend}
                                    end
                            end;
                        _ ->
                            {false, ?T("没有该技能学习数据")}
                    end;
                _ ->
                    {false, ?T("该英雄不能学习此技能，职业不符合")}
            end;
        {false, Msg} ->
            {false, Msg}
    end.
check_skill_career_type(#partner{type = Type}, Pos, SkillId) when Pos == 3 ->
    LimitType =
    case partner_skill_data:get_skill_limit_career(SkillId) of
        [LimitTypeT| _] when is_list(LimitTypeT) ->
            LimitTypeT;
        [LimitTypeT| _] when is_tuple(LimitTypeT) ->
            erlang:tuple_to_list(LimitTypeT);
        LimitTypeT when is_list(LimitTypeT) ->
            LimitTypeT;
        _ ->
            [Type]
    end,
    lists:member(Type, LimitType);
check_skill_career_type(_P, _Pos, _SkillId) ->
    true.

%% @doc 天赋技能升级
-spec lev_up(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
lev_up(Role, PartnerId, Pos) ->
    case check_lev_up(Role, PartnerId, Pos) of
        {false, Msg} ->
            {false, Msg};
        {ok, P = #partner{id = Id, bid = Bid, dower_skill = Skills}, NextSkillId, Expend} ->
            Loss = format:val_to_loss(Expend, partner_skill_lev_up),
            case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                {ok, NRole = #role{partner_bag = PartnerBag = #partner_bag{partner_list = OldLists}}, _} ->
                    log:log_gain(Loss, Role, NRole, ?log_partner_skill_lev_up, util:fbin(?T("天赋升级,id:~wbid:~w位置:~w技能id:~w"), [Id, Bid, Pos, NextSkillId])),
                    NewDowerSkill = lists:keystore(Pos, 1, Skills, {Pos, NextSkillId}),
                    NewP = partner_lib:calc_attr(NRole, P#partner{dower_skill = NewDowerSkill}),
                    NewRole = NRole#role{partner_bag = PartnerBag#partner_bag{partner_list = lists:keyreplace(PartnerId, #partner.id, OldLists, NewP)}},
                    partner:push_ref_partner(NewRole, NewP),

                    SkillLev = case skill_data:get_skill(NextSkillId) of
                                   #skill_data{level = LevT} -> LevT;
                                   _ -> 0
                               end,
                    NewRole3 = cystal_resonate:fire(NewRole),
                    NewRole2 = role_trigger:fire([#evt_partnerskill_learn{lev = SkillLev}, #r_evt_first_partnerskill_learn{cache = #{partner_bid => Bid, lev => SkillLev, skill_id => NextSkillId}}], NewRole3),
                    {ok, NewRole2, NewDowerSkill};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end
    end.
check_lev_up(Role, PartnerId, Pos) ->
    case check_arge(Role, PartnerId, Pos) of
        {ok, P = #partner{dower_skill = Skills}} ->
            case lists:keyfind(Pos, 1, Skills) of
                {Pos, SkillId} ->
                    case partner_skill_data:get_next_skill_info(SkillId) of
                        {NextSkillId, Expend} ->
                            {ok, P, NextSkillId, Expend};
                        _ ->
                            {false, ?T("该技能不能继续升级")}
                    end;
                _ ->
                    ?ERR("[~ts]~w天赋技能升级错误,~w", [Role#role.name, Role#role.id, {PartnerId, Pos}]),
                    {false, ?T("该天赋位没有学习技能, 不能升级")}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 天赋技能遗忘
-spec forget(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
forget(Role, PartnerId, Pos) ->
    case check_forget(Role, PartnerId, Pos) of
        {false, Msg} ->
            {false, Msg};
        {ok, P = #partner{id = Id, bid = Bid, dower_skill = Skills}, Award, Expend, SkillId} ->
            Gain = format:val_to_gain(Award, partner_skill_forget),
            Loss = format:val_to_loss(Expend, partner_skill_forget),
            case role_gain:do_notice(Role, Loss ++ Gain) of
                {ok, NRole = #role{partner_bag = PartnerBag = #partner_bag{partner_list = OldLists}}} ->
                    log:log_gain(Loss ++ Gain, Role, NRole, ?log_partner_skill_forget, util:fbin(?T("天赋遗忘,id:~wbid:~w位置:~w技能id:~w"), [Id, Bid, Pos, SkillId])),
                    NewDowerSkill = lists:keydelete(Pos, 1, Skills),
                    NewP = partner_lib:calc_attr(NRole, P#partner{dower_skill = NewDowerSkill}),
                    NewRole = NRole#role{partner_bag = PartnerBag#partner_bag{partner_list = lists:keyreplace(PartnerId, #partner.id, OldLists, NewP)}},
                    partner:push_ref_partner(NewRole, NewP),
                    NewRole1 = cystal_resonate:fire(NewRole),
                    {ok, NewRole1, NewDowerSkill};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end
    end.

check_forget(Role, PartnerId, Pos) ->
    case check_arge(Role, PartnerId, Pos) of
        {ok, P = #partner{dower_skill = Skills}} ->
            case lists:keyfind(Pos, 1, Skills) of
                {Pos, SkillId} ->
                    case partner_skill_data:get_forget(SkillId) of
                        {Award, Expend} ->
                            {ok, P, Award, Expend, SkillId};
                        _ ->
                            {false, ?T("参数错误")}
                    end;
                _ ->
                    ?ERR("[~ts]~w天赋技能遗忘错误,~w", [Role#role.name, Role#role.id, {PartnerId, Pos}]),
                    {false, ?T("该天赋位没有学习技能, 不能遗忘")}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

%% 参数验证
check_arge(Role, PartnerId, Pos) ->
    case partner_lib:get_partner(Role, PartnerId) of
        #partner{end_time = EndTime} when EndTime =/= 0 ->
            {false, ?T("赋能英雄不能更改天赋")};
        P = #partner{star = Star} ->
            case partner_skill_data:get_pos_limit(Pos) of
                {star, NeedStar} when Star >= NeedStar ->
                    {ok, P};
                _ ->
                    {false, ?T("英雄未达到该天赋位开启条件")}
            end;
        _ ->
            {false, ?T("找不到该英雄")}
    end.