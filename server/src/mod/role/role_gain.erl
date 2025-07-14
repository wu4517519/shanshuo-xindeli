%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2016, liwl
%%% @doc
%%% 损益操作
%%% @end
%%% Created : 15 Dec 2016 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(role_gain).

-export([
          do/2
         , do/3
         , do_notice/2
         , do_notice/3
         , do_mail/5
         , do_mail/6
         , do_mail_and_notice/5
         , do_mail_and_notice/6
         , auto_sell_eqm/1
         , gain_notice/3
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("gain.hrl").
-include("assets.hrl").
-include("log.hrl").
-include("item_make_flag.hrl").
-include("item.hrl").
-include("package.hrl").
-include("trigger.hrl").
-include("var.hrl").
-include("exchange.hrl").
-include("say.hrl").
-include("role_misc.hrl").
-include("holiday_merge_goal.hrl").
-include("drama.hrl").
-include("weekly.hrl").
-include("personal_push.hrl").

%% 损益gl操作参数（更新列表, 更新参数, 额外参数） 该结构尽量不要在本模块以外使用
-record(role_gain_args, {
        %% 需要刷新的物品列表
        refresh_items = []
        %% 资产推送参数
        , push_assets = []
        %% 活动资产推送参数
        , push_holiday_assets = []
        %% 额外参数
        , ext_args = []
        %% 需要刷新的伙伴
        , refresh_partners = [] :: [integer()]
        %% 需要刷新的伙伴神器
        , refresh_partner_artiface = [] :: [#item{}]
        %% 损益事件
        , evts = []
        %% 损益事件
        , log_name = <<>>
    }).

%%%===================================================================
%%% API
%%%===================================================================



%% @doc 执行损益列表处理
%% 整个列表构成一个事务，如果其中某一个处理失败，则放弃前面所有操作成功的项
-spec do(#role{}, [#gain{} | #loss{}]) -> {ok, #role{}} | {false, #gain{} | #loss{}}.
do(Role, List) ->
    case do(Role, List, #gain_loss_opts{}) of
        {ok, NewRole, _RtnOpts} ->
            {ok, NewRole};
        {false, L} ->
            {false, L}
    end.

%% @doc 带参数的执行损益列表处理
%% 整个列表构成一个事务，如果其中某一个处理失败，则放弃前面所有操作成功的项
-spec do(Role, List, Opts) -> {ok, NewRole, #gain_loss_opts{}} | {false, GL} | {false, Msg} when
      Role :: #role{},
      List :: [#gain{} | #loss{}],
      Opts :: #gain_loss_opts{},
      NewRole :: #role{},
      GL :: #gain{} | #loss{},
      Msg :: binary().

do(Role, [], DoOpts) ->
    {ok, Role, DoOpts};
do(Role, List, DoOpts = #gain_loss_opts{}) ->
    case to_do(List, Role, DoOpts) of
        {ok, NewRole, NewDoOpts, _FailList} ->
            {ok, NewRole, NewDoOpts};
        {false, L} ->
            {false, L}
    end;
do(#role{name = Name}, _List, DoOpts) ->
    ?ERR("[name:~ts]错误损益操作参数:~w", [Name, DoOpts]),
    {false, ?T("错误的损益操作参数")}.

%% @doc 失败则发邮件
-spec do_mail(#role{}, list(), bitstring(), bitstring(), bitstring()) -> {ok, #role{}, #gain_loss_opts{}} | {false, bitstring()}.
do_mail(Role, GL, Title, Subject, Remark) ->
    do_mail(Role, GL, Title, Subject, Remark, #gain_loss_opts{}).
do_mail(Role, [], _Title, _Subject, _Remark, DoOpts) ->
    {ok, Role, DoOpts};
do_mail(Role, GL, Title, Subject, Remark, DoOpts) ->
    case to_do(GL, Role, DoOpts) of
        {ok, NRole, Opts, []} ->
            {ok, NRole, Opts};
        {ok, Role1, Opts, FailList} ->
            {Items, Assets} = format:gain_to_items_assets(FailList),
            {ok, NRole} = mail:add(Role1, {Title, Subject, Assets, Items, Remark}),
            {ok, NRole, Opts};
        {false, _} ->
            {Items, Assets} = format:gain_to_items_assets(GL),
            {ok, NRole} = mail:add(Role, {Title, Subject, Assets, Items, Remark}),
            {ok, NRole, DoOpts}
    end.

do_mail_and_notice(Role, GL, Title, Subject, Remark) ->
    do_mail_and_notice(Role, GL, Title, Subject, Remark, #gain_loss_opts{}).
do_mail_and_notice(Role, [], _Title, _Subject, _Remark, DoOpts) ->
    {ok, Role, DoOpts};
do_mail_and_notice(Role, GL, Title, Subject, Remark, DoOpts) ->
    case to_do(GL, Role, DoOpts) of
        {ok, NRole, Opts, []} ->
            gain_notice(NRole, Opts, DoOpts),
            {ok, NRole, Opts};
        {ok, Role1, Opts, FailList} ->
            {Items, Assets} = format:gain_to_items_assets(FailList),
            {ok, NRole} = mail:add(Role1, {Title, Subject, Assets, Items, Remark}),
            gain_notice(NRole, Opts, DoOpts),
            {ok, NRole, Opts};
        {false, _} ->
            {Items, Assets} = format:gain_to_items_assets(GL),
            {ok, NRole} = mail:add(Role, {Title, Subject, Assets, Items, Remark}),
            {ok, NRole, DoOpts}
    end.

%% @doc 执行损益并发送相关信息
-spec do_notice(list(), #role{}, pos_integer()) -> {ok, #role{}} | {false, #loss{} | #gain{}}.
do_notice(Role, List) ->
    do_notice(Role, List, #gain_loss_opts{}).
do_notice(Role, List, NoticeOpt = #gain_loss_opts{}) ->
    case to_do(List, Role, NoticeOpt) of
        {ok, NewRole, GLOpts = #gain_loss_opts{}, _FailList} ->
            gain_notice(NewRole, GLOpts, NoticeOpt),
            {ok, NewRole};
        Other ->
            Other
    end;
do_notice(Role, List, ShowType) when is_integer(ShowType) ->
    NoticeOpt = #gain_loss_opts{type = ShowType},
    do_notice(Role, List, NoticeOpt).

%% @doc 初始日志缓存
-spec init_log() -> ok.
init_log() ->
    put(role_loss_items, []),
    put(role_gain_items, []),
    put(role_gain_log_items, []).

%% @doc 自动出售装备
auto_sell_eqm(Role) ->
    case erase(auto_sell_eqm_list) of 
        L = [_ | _] ->
            ?DEBUG("auto_sell_eqm_list=========+~w", [L]),
            role:redirect(Role, 10522, {?package_type_eqm, L});
        _ -> skip 
    end.

%% 损益操作处理
to_do(List, Role = #role{}, DoOpts) ->
    case preprocess_items(List, Role, DoOpts) of
        {ok, List1} ->
            fun_call:trans_begin(),
            init_log(),
            %% 成功的GL, 更新参数(更新列表, 更新参数, 额外参数)
            case gl_all(List1, Role, [], #role_gain_args{log_name = DoOpts#gain_loss_opts.log_name}, DoOpts#gain_loss_opts.is_continue, []) of
                {ok, GlRole, NewGL, Args = #role_gain_args{evts = Evts}, FailList} ->
                    %% 通知客户端
                    GainRole = refresh(Args, GlRole#role{is_gain = ?true}),
                    NRole = role_trigger:fire(lists:reverse(Evts), GainRole),
                    fun_call:trans_flush(),
                    NewDoOpts = DoOpts#gain_loss_opts{return_gl = NewGL},
                    {ok, NRole, NewDoOpts, FailList};
                {false, L} ->
                    gl_fail(Role, L, DoOpts),
                    fun_call:trans_clean(),
                    NewL = gl_fail_no_notice(L, DoOpts),  %% 应客户端要求，若有来源弹框则不飘字
                    {false, NewL}
            end;
        {false, G} ->
            {false, G}
    end.

%% @doc 损益操作的刷新，列表全部成功之后才推送，避免回滚带来的问题
-spec gl_all(GL, Role, AccGL, Args, IsContinue, FailList) -> {ok, NewRole, NewGL, NewArgs, NewFailList} | {false, False} when
    GL :: [#gain{} | #loss{}],
    AccGL :: [#gain{} | #loss{}],
    NewGL :: [#gain{} | #loss{}],
    Role :: #role{},
    NewRole :: #role{},
    False :: #gain{} | #loss{},
    Args :: #role_gain_args{},
    IsContinue :: false | true,
    FailList :: [#gain{} | #loss{}],
    NewArgs :: #role_gain_args{},
    NewFailList :: [#gain{} | #loss{}].

gl_all([], Role, GL, Args = #role_gain_args{}, _IsContinue, FailList) ->
    NewGL = case GL of [_ | _] -> lists:reverse(GL); _ -> [] end,
    {ok, Role, NewGL, Args, FailList};
gl_all([H | T], Role, NewGL, Args, IsContinue, FailList) ->
    case gl(H, Args, Role) of
        {ok, NewRole} ->
            gl_all(T, NewRole, [H | NewGL], Args, IsContinue, FailList);
        {ok, NewRole, NewArgs} ->
            gl_all(T, NewRole, [H | NewGL], NewArgs, IsContinue, FailList);
        {ok, NewRole, GL = [_ | _], NewArgs} ->
            gl_all(T, NewRole, GL ++ NewGL, NewArgs, IsContinue, FailList);
        {ok, NewRole, [], NewArgs} ->
            gl_all(T, NewRole, NewGL, NewArgs, IsContinue, FailList);
        {false, L} ->
            case IsContinue of
                false -> {false, L};
                true ->
                    gl_all(T, Role, NewGL, Args, IsContinue, [H | FailList])
            end;
        _Unkown ->
            ?ERR("[~s]错误的损益[GL:~w]操作的刷新返回值[Err:~w]", [Role#role.name, H, _Unkown]),
            {false, H}
    end.

%% 损益操作刷新
%% Refreshlist : 物品改变
%% IsAssets : 财富资产变化,经验变化
refresh(
    #role_gain_args{
        refresh_items = RefreshItems
        ,push_assets = PushAssets
        ,push_holiday_assets = PushHolidayAssets
        ,ext_args = ExtArgs
    },
    Role = #role{id = _MixId, name = _RName, account = _Account, platform = _Platform}
) ->
    case lists:member(assets, PushAssets) of
        true -> role_lib:push_assets(Role);
        false -> skip
    end,
    case PushHolidayAssets of
        [_|_] ->
            role_lib:push_holiday_assets_ref(Role, PushHolidayAssets);
        _ ->
            skip
    end,
    package:push_gain(RefreshItems, Role),
    %% package:push_gain(RefreshRefines, Role),
    %% item:gain_item_log(RefreshItems, {MixId, RName, Account, Platform}),
    %%item_del_log(get(role_gain_item_del_flagcode), Role),
%%     partner:push_changed(Role, PartnerIds),
%%     partner_eqm:notify_eqms_add_to_bag(Role, Eqm, ?true),
%%     partner_awaken:push_add_new_halo(Role, Halo),
%%     check_auto_sell_eqm(Eqm, var:get_var(Role, other, ?var_other_auto_sell_eqm, [])),
%%     partner:push_changed(Role, PartnerIds),
    case lists:keyfind(?package_type_eqm, 1, RefreshItems) of
        {_PackType, AddEqms, _DelEqms, _RefEqms} ->
            check_auto_sell_eqm(AddEqms, var:get_var(Role, other, ?var_other_auto_sell_eqm, []));
        _ -> ok
    end,
    do_run_ext(ExtArgs, Role).

%% 额外参数进行处理
do_run_ext([], Role) -> Role;
do_run_ext([_ | T], Role) ->
    do_run_ext(T, Role).

%% @doc 更新损益操作参数的刷新数据
update_gl_refresh(Label = assets, Args = #role_gain_args{push_assets = PushAssets}) ->
    NewPushAssets = [Label | lists:delete(Label, PushAssets)],
    Args#role_gain_args{push_assets = NewPushAssets};
update_gl_refresh({refresh_holiday_assets, Id, Val}, Args = #role_gain_args{push_holiday_assets = PushAssets}) ->
    NewPushAssets = lists:keystore(Id, 1, PushAssets, {Id, Val}),
    Args#role_gain_args{push_holiday_assets = NewPushAssets};
update_gl_refresh({refresh_items, Refresh = {Type, Add, Del, Update}}, Args = #role_gain_args{refresh_items = RefreshItems}) ->
    NewRefreshItems =
        case lists:keyfind(Type, 1, RefreshItems) of
            {Type, AddAcc, DelAcc, UpdateAcc} ->
                UpdateAcc0 = [I || I <- UpdateAcc, not lists:keymember(I#item.id, #item.id, Update)],
                NewRefresh = {Type, Add ++ AddAcc, Del ++ DelAcc, Update ++ UpdateAcc0},
                lists:keystore(Type, 1, RefreshItems, NewRefresh);
            _ ->
                [Refresh | RefreshItems]
        end,
    Args#role_gain_args{refresh_items = NewRefreshItems};
update_gl_refresh({refresh_partner, PartnerIds}, Args = #role_gain_args{refresh_partners = Ids}) ->
    Args#role_gain_args{refresh_partners = lists:usort(Ids ++ PartnerIds)};
update_gl_refresh({refresh_partner_artiface, AddArtifaceBag}, Args = #role_gain_args{refresh_partner_artiface = Old}) ->
    Args#role_gain_args{refresh_partner_artiface = lists:usort(Old ++ AddArtifaceBag)};
update_gl_refresh(Label, Args) ->
    ?ERR("未知的更新损益操作参数标签[Label:~w]", [Label]),
    Args.

%% 数值异常过滤
gl(G = #gain{val = Val}, _Args, _Role) when is_integer(Val) andalso Val < 0 ->
    {false, G#gain{msg = ?T("数值异常")}};
gl(L = #loss{val = Val}, _Args, _Role) when is_integer(Val) andalso Val < 0 ->
    {false, L#loss{msg = ?T("数值异常")}};
gl(G = #gain{}, _Args, #role{name = Name, misc = #role_misc{need_captcha = 1}, m_drama = #m_drama{guide_list = []}})  ->
    ?ERR("~ts 验证码锁定状态中", [Name]),
    captcha:check(monitor, 0, {}),
    {false, G#gain{msg = ?T("请先通过验证")}};
gl(L = #loss{}, _Args, #role{name = Name, misc = #role_misc{need_captcha = 1}, m_drama = #m_drama{guide_list = []}}) ->
    ?ERR("~ts 验证码锁定状态中", [Name]),
    captcha:check(monitor, 0, {}),
    {false, L#loss{msg = ?T("请先通过验证")}};

%% 加经验
gl(
    G = #gain{label = exp, val = AddVal},
    Args = #role_gain_args{},
    Role = #role{lev = Lev, assets = #assets{exp = Exp}}
 ) ->
    NewAddVal = world_lev:calc_exp(Role, AddVal),
%%    NewAddVal = case role_auth:get_desc_exp(Role) of
%%                    DescExp -> util:ceil(NewAddValT * DescExp * 0.001);
%%                    _ -> NewAddValT
%%                end,
    NewExp = Exp + NewAddVal,
    Gains = [G#gain{val = NewAddVal}],
    case get_next_lev(Role, NewExp) of
        {ok, {Lev, NExp}, NextRole = #role{assets = NextAssets}} ->
            NewAssets = NextAssets#assets{exp = NExp},
            NewRole = NextRole#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args),
            add_log_item(gain, {?assets_exp, NewAddVal}),
            {ok, NewRole, Gains, NewArgs};
        {ok, {NewLev, RestExp}, NextRole = #role{assets = NextAssets}} ->
            NewAssets = NextAssets#assets{exp = RestExp},

            NewRole = NextRole#role{lev = NewLev, uplev_time = date:unixtime(), assets = NewAssets, need_sync = ?true},
            NewArgs = update_gl_refresh(assets, Args),
            add_log_item(gain, {?assets_exp, NewAddVal}),
            {ok, NewRole, Gains, NewArgs}
    end;

%% 充值加入累计充值 @todo 日志
gl(
    G = #gain{label = gold_acc, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{gold_acc = GoldAcc}}
 ) ->
    NewAssets = Assets#assets{gold_acc = min(GoldAcc + Val, ?gain_max_int)},
    Gains = [G],
    NewArgs = update_gl_refresh(assets, Args),
    NewRole = Role#role{assets = NewAssets},
    {ok, NewRole, Gains, NewArgs};

%% 增加VIP经验
gl(
    G = #gain{label = vip_exp, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{vip_exp = VipExp}}
 ) ->
    NewVipExp = min(VipExp + Val, ?gain_max_int),
    NewAssets =  Assets#assets{vip_exp = NewVipExp},
    Gains = [G],
    NewRole = vip:calc_lev(Role#role{assets = NewAssets, need_sync = ?true}),
    NewArgs = update_gl_refresh(assets, Args),
    %% add_log_item(gain, {?assets_vip_exp, NewVipExp}),
    {ok, NewRole, Gains, NewArgs};

%% 加钻石
gl(
    G = #gain{label = gold, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{gold = Gold}}
 ) ->
    Gains = [G],
    NewAssets =  Assets#assets{gold = min(Gold + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets, need_sync = ?true},
    NewRole1 = role_weekly:fire(NewRole0, {add_gold, Val}),
    NewRole2 = role_trigger:fire(#evt_get_gold{count = Val}, NewRole1),
    NewRole = var:add_list_val(NewRole2, day, ?var_day_assets, ?assets_gold, Val),
    NewEvts = [#evt_gain_gold{val = Val} | Evts],
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
    add_log_item(gain, {?assets_gold, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = gold, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{gold = Gold}}
 ) ->
    case Gold >= Val of
        true ->
            NewRole = Role#role{assets = Assets#assets{gold = Gold - Val}, need_sync = ?true},
            NewEvts = [#evt_loss_gold{val = Val}, #evt_loss_assets{id = item_data:assets_atom2code(gold), val = Val} | Evts],
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
            Count = var:get_list_val(NewRole, acc, ?var_loss_assets, ?assets_gold, 0),
            NewRole2 = var:set_list_val(NewRole, acc, ?var_loss_assets, ?assets_gold, Count + Val),
            NewRole3 = days_rank_mgr:in_rank(loss_gold, NewRole2, Val),
            add_log_item(loss, {?assets_gold, Val}),
            {ok, NewRole3, NewArgs};
        false ->
            {false, L#loss{reason = no, own_val = Gold}}
    end;

%% 加钻石
gl(
    G = #gain{label = red_gold, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{red_gold = RedGold}}
 ) ->
    Gains = [G],
    NewAssets =  Assets#assets{red_gold = min(RedGold + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets, need_sync = ?true},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_red_gold, Val),
    NewEvts = [#evt_gain_red_gold{val = Val} | Evts],
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
    add_log_item(gain, {?assets_red_gold, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = red_gold, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{red_gold = Gold}}
 ) ->
    case Gold >= Val of
        true ->
            NewRole = Role#role{assets = Assets#assets{red_gold = Gold - Val}, need_sync = ?true},
            NewEvts = [#evt_loss_red_gold{val = Val}, #evt_loss_assets{id = item_data:assets_atom2code(red_gold), val = Val} | Evts],
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
            Count = var:get_list_val(NewRole, acc, ?var_loss_assets, ?assets_red_gold, 0),
            NewRole2 = var:set_list_val(NewRole, acc, ?var_loss_assets, ?assets_red_gold, Count + Val),
            add_log_item(loss, {?assets_red_gold, Val}),
            {ok, NewRole2, NewArgs};
        false ->
            {false, L#loss{reason = no, own_val = Gold}}
    end;

%% 优先消耗红钻，再消耗蓝钻
gl(
    L = #loss{label = red_gold_or_gold, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{gold = Gold, red_gold = RedGold}}
   ) ->
    if
        RedGold >= Val ->
            NewRole = Role#role{assets = Assets#assets{red_gold = RedGold - Val}, need_sync = ?true},
            NewEvts = [#evt_loss_red_gold{val = Val}, #evt_loss_assets{id = item_data:assets_atom2code(red_gold), val = Val} | Evts],
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
            Count = var:get_list_val(NewRole, acc, ?var_loss_assets, ?assets_red_gold, 0),
            NewRole2 = var:set_list_val(NewRole, acc, ?var_loss_assets, ?assets_red_gold, Count + Val),
            add_log_item(loss, {?assets_red_gold, Val}),
            {ok, NewRole2, [#loss{label = red_gold, val = Val}], NewArgs};
        Gold + RedGold >= Val ->
            SubGold = Val - RedGold,
            NewGold = Gold - SubGold,
            NewRole = Role#role{assets = Assets#assets{gold = NewGold, red_gold = 0}, need_sync = ?true},
            NewEvts = [#evt_loss_gold{val = SubGold}, #evt_loss_red_gold{val = RedGold}, #evt_loss_red_gold_or_gold{val = Val},
                #evt_loss_assets{id = item_data:assets_atom2code(red_gold), val = RedGold},
                #evt_loss_assets{id = item_data:assets_atom2code(gold), val = SubGold} | Evts],
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
            Count = var:get_list_val(NewRole, acc, ?var_loss_assets, ?assets_gold, 0),
            RedCount = var:get_list_val(NewRole, acc, ?var_loss_assets, ?assets_red_gold, 0),
            NewRole2 = var:set_list_val(NewRole, acc, ?var_loss_assets, ?assets_gold, Count + SubGold),
            NewRole3 = var:set_list_val(NewRole2, acc, ?var_loss_assets, ?assets_red_gold, RedCount + RedGold),
            NewRole4 = days_rank_mgr:in_rank(loss_gold, NewRole3, SubGold),
            add_log_item(loss, [{?assets_gold, SubGold}, {?assets_red_gold, RedGold}]),
            {ok, NewRole4, [#loss{label = red_gold, val = RedGold}, #loss{label = gold, val = SubGold}], NewArgs};
        true ->
            {false, L#loss{reason = no, own_val = Gold}}
    end;

%% 加金币
gl(
    G = #gain{label = coin, val = Val, flag = Flag},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{coin = Coin}}
 ) ->
    Gains = [G],
    NewAssets = Assets#assets{coin = min(Coin + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = assets:add_day_val(NewRole0, Flag, ?assets_coin, Val),
    NewEvts = [#evt_gain_coin{val = Val} | Evts],
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
    add_log_item(gain, {?assets_coin, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = coin, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{coin = Coin}}
 ) ->
    case Coin >= Val of
        true ->
            NewAssets = Assets#assets{coin = Coin - Val},
            NewRole = Role#role{assets = NewAssets},
            NewEvts = [#evt_loss_coin{val = Val} | Evts],
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
            Count = var:get_list_val(NewRole, acc, ?var_loss_assets, ?assets_coin, 0),
            NewRole2 = var:set_list_val(NewRole, acc, ?var_loss_assets, ?assets_coin, Count + Val),
            add_log_item(loss, {?assets_coin, Val}),
            {ok, NewRole2, NewArgs};
        false ->
            {false, L#loss{reason = no, own_val = Coin}}
    end;

%% 加银币
gl(
    G = #gain{label = silver_coin, val = Val, flag = Flag},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{silver_coin = Coin}}
 ) ->
    Gains = [G],
%%    NewVal = case role_auth:get_desc_exp(Role) of
%%                 DescExp -> util:ceil(Val * DescExp * 0.001);
%%                 _ -> Val
%%             end,
    NewAssets = Assets#assets{silver_coin = min(Coin + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = assets:add_day_val(NewRole0, Flag, ?assets_silver_coin, Val),
    NewEvts = [#evt_gain_silver_coin{val = Val} | Evts],
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
    add_log_item(gain, {?assets_silver_coin, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = silver_coin, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{silver_coin = Coin}}
 ) ->
    case Coin >= Val of
        true ->
            NewAssets = Assets#assets{silver_coin = Coin - Val},
            NewRole = Role#role{assets = NewAssets},
            NewEvts = [#evt_loss_silver_coin{val = Val} | Evts],
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
            Count = var:get_list_val(NewRole, acc, ?var_loss_assets, ?assets_silver_coin, 0),
            NewRole2 = var:set_list_val(NewRole, acc, ?var_loss_assets, ?assets_silver_coin, Count + Val),
            add_log_item(loss, {?assets_silver_coin, Val}),
            {ok, NewRole2, NewArgs};
        false ->
            {false, L#loss{reason = no, own_val = Coin, msg = ?T("银币不足")}}
    end;

%% 体力
gl(
    G = #gain{label = energy, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{energy = Value}}
 ) ->
    Gains = [G],
    NewAssets = Assets#assets{energy = min(Value + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_energy, Val),
    NewEvts = [#evt_gain_energy{val = Val} | Evts],
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
    add_log_item(gain, {?assets_energy, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = energy, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{energy = OldValue}}
 ) ->
    case OldValue >= Val of
        true ->
            NewAssets = Assets#assets{energy = OldValue - Val},
            NewRole = Role#role{assets = NewAssets},
            NewEvts = [#evt_loss_energy{val = Val} | Evts],
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
            add_log_item(loss, {?assets_energy, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, own_val = OldValue}}
    end;

%% 英雄经验池
gl(
    G = #gain{label = hero_exp, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{hero_exp = Value}}
 ) ->
    Gains = [G],
    NewAssets = Assets#assets{hero_exp = min(Value + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_hero_exp, Val),
    NewArgs = update_gl_refresh(assets, Args),
    add_log_item(gain, {?assets_hero_exp, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = hero_exp, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{hero_exp = OldValue}}
 ) ->
    case OldValue >= Val of
        true ->
            NewAssets = Assets#assets{hero_exp = OldValue - Val},
            NewRole = Role#role{assets = NewAssets},
            NewEvts = [#evt_loss_hero_exp{val = Val} | Evts],
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
            add_log_item(loss, {?assets_hero_exp, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("英雄经验不足"), own_val = OldValue}}
    end;

%% 竞技积分
gl(
    G = #gain{label = arena_cent, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{arena_cent = Value}}
 ) ->
    Gains = [G],
    NewAssets = Assets#assets{arena_cent = min(Value + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_arena_cent, Val),
    NewArgs = update_gl_refresh(assets, Args),
    add_log_item(gain, {?assets_arena_cent, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = arena_cent, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{arena_cent = OldValue}}
 ) ->
    case OldValue >= Val of
        true ->
            NewAssets = Assets#assets{arena_cent = OldValue - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args),
            add_log_item(loss, {?assets_arena_cent, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("竞技积分不足"), own_val = OldValue}}
    end;

%% 竞技竞猜积分
gl(
    G = #gain{label = arena_guesscent, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{arena_guesscent = Value}}
 ) ->
    Gains = [G],
    NewAssets = Assets#assets{arena_guesscent = min(Value + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_arena_guesscent, Val),
    NewArgs = update_gl_refresh(assets, Args),
    add_log_item(gain, {?assets_arena_guesscent, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = arena_guesscent, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{arena_guesscent = OldValue}}
 ) ->
    case OldValue >= Val of
        true ->
            NewAssets = Assets#assets{arena_guesscent = OldValue - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args),
            add_log_item(loss, {?assets_arena_guesscent, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("竞技竞猜积分不足"), own_val = OldValue}}
    end;

%% 冠军币
gl(
    G = #gain{label = cluster_guess_cent, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{cluster_guess_cent = Value}}
 ) ->
    Gains = [G],
    NewAssets = Assets#assets{cluster_guess_cent = min(Value + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_cluster_guess_cent, Val),
    NewArgs = update_gl_refresh(assets, Args),
    add_log_item(gain, {?assets_cluster_guess_cent, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = cluster_guess_cent, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{cluster_guess_cent = OldValue}}
 ) ->
    case OldValue >= Val of
        true ->
            NewAssets = Assets#assets{cluster_guess_cent = OldValue - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args),
            add_log_item(loss, {?assets_cluster_guess_cent, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("冠军币不足"), own_val = OldValue}}
    end;

%% 巅峰币
gl(
    G = #gain{label = peak_guess_cent, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{peak_guess_cent = Value}}
 ) ->
    Gains = [G],
    NewAssets = Assets#assets{peak_guess_cent = min(Value + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_peak_guess_cent, Val),
    NewArgs = update_gl_refresh(assets, Args),
    add_log_item(gain, {?assets_peak_guess_cent, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = peak_guess_cent, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{peak_guess_cent = OldValue}}
 ) ->
    case OldValue >= Val of
        true ->
            NewAssets = Assets#assets{peak_guess_cent = OldValue - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args),
            add_log_item(loss, {?assets_peak_guess_cent, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("巅峰币不足"), own_val = OldValue}}
    end;

%% 英魂之心
%%  gl(
%%      G = #gain{label = hero_soul_coin, val = Val},
%%      Args = #role_gain_args{},
%%      Role = #role{assets = Assets = #assets{hero_soul_coin = Value}}
%%   ) ->
%%      Gains = [G],
%%      NewAssets = Assets#assets{hero_soul_coin = min(Value + Val, ?gain_max_int)},
%%      NewRole0 = Role#role{assets = NewAssets},
%%      NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_hero_soul_coin, Val),
%%      NewArgs = update_gl_refresh(assets, Args),
%%      add_log_item(gain, {?assets_hero_soul_coin, Val}),
%%      {ok, NewRole, Gains, NewArgs};
%%  gl(
%%      L = #loss{label = hero_soul_coin, val = Val},
%%      Args = #role_gain_args{},
%%      Role = #role{assets = Assets = #assets{hero_soul_coin = OldValue}}
%%   ) ->
%%      case OldValue >= Val of
%%          true ->
%%              NewAssets = Assets#assets{hero_soul_coin = OldValue - Val},
%%              NewRole = Role#role{assets = NewAssets},
%%              NewArgs = update_gl_refresh(assets, Args),
%%              add_log_item(loss, {?assets_hero_soul_coin, Val}),
%%              {ok, NewRole, NewArgs};
%%          false ->
%%              {false, L#loss{reason = no, msg = ?T("英魂之心不足"), own_val = OldValue}}
%%      end;

%% 圣羽
gl(
    G = #gain{label = feather_exchange, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{feather_exchange = Value}}
 ) ->
    Gains = [G],
    NewAssets = Assets#assets{feather_exchange = min(Value + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_feather_exchange, Val),
    NewArgs = update_gl_refresh(assets, Args),
    add_log_item(gain, {?assets_feather_exchange, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = feather_exchange, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{feather_exchange = OldValue}}
 ) ->
    case OldValue >= Val of
        true ->
            NewAssets = Assets#assets{feather_exchange = OldValue - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args),
            add_log_item(loss, {?assets_feather_exchange, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("圣羽不足"), own_val = OldValue}}
    end;

%% 勇者凭证
gl(
    G = #gain{label = brave_symbol, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{brave_symbol = Value}}
) ->
    Gains = [G],
    NewAssets = Assets#assets{brave_symbol = min(Value + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_brave_symbol, Val),
    NewArgs = update_gl_refresh(assets, Args),
    add_log_item(gain, {?assets_brave_symbol, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = brave_symbol, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{brave_symbol = OldValue}}
) ->
    case OldValue >= Val of
        true ->
            NewAssets = Assets#assets{brave_symbol = OldValue - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args),
            add_log_item(loss, {?assets_brave_symbol, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("勇者凭证不足"), own_val = OldValue}}
    end;

%% 活跃度
gl(
    G = #gain{label = activity, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{activity = Value}}
 ) ->
    Gains = [G],
    NewAssets = Assets#assets{activity = min(Value + Val, ?gain_max_int)},
    NewRole = Role#role{assets = NewAssets},
    NewEvts = [#evt_gain_activity{val = Val} | Evts],
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
    add_log_item(gain, {?assets_activity, Val}),
    {ok, NewRole, Gains, NewArgs};

%% 帮贡处理
gl(
    G = #gain{label = guild, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{guild = OldVal}}
 ) ->
    Gains = [G],
    NewAssets =  Assets#assets{guild = min(OldVal + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets, need_sync = ?true},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_guild, Val),
    NewEvts = [#evt_gain_guild{val = Val} | Evts],
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
    add_log_item(gain, {?assets_guild, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = guild, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{guild = OldVal}}
 ) ->
    case OldVal >= Val of
        true ->
            NewRole = Role#role{assets = Assets#assets{guild = OldVal - Val}, need_sync = ?true},
            NewEvts = [#evt_loss_guild{val = Val} | Evts],
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("公会贡献不足"), own_val = OldVal}}
    end;

%% 竞技积分
gl(
    G = #gain{label = friend_point, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{friend_point = Value}}
   ) ->
    Gains = [G],
    NewAssets = Assets#assets{friend_point = min(Value + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_friend_point, Val),
    NewArgs = update_gl_refresh(assets, Args),
    add_log_item(gain, {?assets_friend_point, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = friend_point, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{friend_point = OldValue}}
   ) ->
    case OldValue >= Val of
        true ->
            NewAssets = Assets#assets{friend_point = OldValue - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args),
            add_log_item(loss, {?assets_friend_point, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("友情点不足"), own_val = OldValue}}
    end;

%% BOSS积分
gl(
    G = #gain{label = boss_point, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{boss_point = Value}}
   ) ->
    Gains = [G],
    NewAssets = Assets#assets{boss_point = min(Value + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_boss_point, Val),
    NewArgs = update_gl_refresh(assets, Args),
    add_log_item(gain, {?assets_boss_point, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = boss_point, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{boss_point = OldValue}}
   ) ->
    case OldValue >= Val of
        true ->
            NewAssets = Assets#assets{boss_point = OldValue - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args),
            add_log_item(loss, {?assets_boss_point, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("橙装碎片不足"), own_val = OldValue}}
    end;

%% 星魂
gl(
    G = #gain{label = star_hun, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{star_hun = Value}}
   ) ->
    Gains = [G],
    NewAssets = Assets#assets{star_hun = min(Value + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_star_hun, Val),
    NewArgs = update_gl_refresh(assets, Args),
    add_log_item(gain, {?assets_star_hun, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = star_hun, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{star_hun = OldValue}}
   ) ->
    case OldValue >= Val of
        true ->
            NewAssets = Assets#assets{star_hun = OldValue - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args),
            add_log_item(loss, {?assets_star_hun, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("星魂不足"), own_val = OldValue}}
    end;

%% 探宝积分
gl(
    G = #gain{label = star_point, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{star_point = Value}}
) ->
    Gains = [G],
    NewAssets = Assets#assets{star_point = min(Value + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_star_point, Val),
    NewArgs = update_gl_refresh(assets, Args),
    add_log_item(gain, {?assets_star_point, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = star_point, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{star_point = OldValue}}
) ->
    case OldValue >= Val of
        true ->
            NewAssets = Assets#assets{star_point = OldValue - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args),
            add_log_item(loss, {?assets_star_point, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("探宝积分不足"), own_val = OldValue}}
    end;

%% 活动道具扣除
gl(
    G = #gain{label = holiday_item, val = {Id, Val}},
    Args = #role_gain_args{},
    Role = #role{holiday_assets = Assets, pid = RolePid}
) ->
    MergeGoalId = ?goal_base_id,
    case Id =:= MergeGoalId of
        true ->
            holiday_merge_goal_mgr:info({add_score, RolePid, Val});
        _ ->
            skip
    end,
    Gains = [G],
    OldVal = list_util:keyfind(Id, Assets, 0),
    NewAssets = lists:keystore(Id, 1, Assets, {Id, Val + OldVal}),
    NewRole = Role#role{holiday_assets = NewAssets},
    day_goals_new:push_change_lev(NewRole, Id),
    holiday_war_order:push_change_lev(NewRole, Id),
    holiday_new_war_order:push_change_lev(NewRole, Id),
    NewArgs = update_gl_refresh({refresh_holiday_assets, Id, Val + OldVal}, Args),
    add_log_item(gain, {Id, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    G = #gain{label = holiday_item, val = {Id, _, Val}},
    Args = #role_gain_args{},
    Role = #role{holiday_assets = Assets, pid = RolePid}
) ->
    MergeGoalId = ?goal_base_id,
    case Id =:= MergeGoalId of
        true ->
            holiday_merge_goal_mgr:info({add_score, RolePid, Val});
        _ ->
            skip
    end,
    Gains = [G],
    OldVal = list_util:keyfind(Id, Assets, 0),
    NewAssets = lists:keystore(Id, 1, Assets, {Id, Val + OldVal}),
    NewRole = Role#role{holiday_assets = NewAssets},
    holiday_new_war_order:push_change_lev(NewRole, Id),
    NewArgs = update_gl_refresh({refresh_holiday_assets, Id, Val + OldVal}, Args),
    add_log_item(gain, {Id, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = holiday_item, val = [{Id, Val}|_]},
    Args = #role_gain_args{},
    Role = #role{holiday_assets = Assets}
) ->
    OldVal = list_util:keyfind(Id, Assets, 0),
    case OldVal >= Val of
        true ->
            NewAssets = lists:keystore(Id, 1, Assets, {Id, OldVal - Val}),
            add_log_item(loss, {Id, Val}),
            NewRole = Role#role{holiday_assets = NewAssets},
            NewArgs = update_gl_refresh({refresh_holiday_assets, Id, OldVal - Val}, Args),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("道具不足"), own_val = OldVal}}
    end;

%% 获得物品
%% Iteminfo = [{BaseId, Bind, Num} | ..]
gl(
    G = #gain{label = item_base_id_to_bag, val = ItemInfo, flag = Flag},
    Args = #role_gain_args{evts = Evts},
    Role = #role{}
 ) when is_list(ItemInfo) ->
    put(role_item_make_flag, Flag),
    case package:add_auto_overlap(ItemInfo, Role#role.p_bag) of
        {ok, NewPackage, RefItems, AddItems} ->
            erase(role_item_make_flag),
            Role1 = role_weekly:fire(Role, {add_recruit_or_crystal, ItemInfo}),
            Role2 = gift_trigger:fire(Role1, get_rune_lev, [{?artifact_item, ItemInfo}, {?gain_flag, Flag}]),
            NRole = Role2#role{p_bag = NewPackage, need_sync = ?true},
            put(role_gain_items, AddItems ++ get(role_gain_items)),
            EvtItems = to_gain_evt(ItemInfo, [], Flag),
            NewEvts = EvtItems ++ Evts,
            add_log_item(gain, ItemInfo),
            Refresh = {?package_type_bag, AddItems, [], RefItems},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            case [I || I = #item{type = ?item_type_partner_artiface} <- AddItems] of
                ItemsT = [_|_] ->
                    {ok, NRole, [G#gain{val = ItemsT}], NewArgs};
                _ ->
                    {ok, NRole, NewArgs}
            end;
        full ->
            erase(role_item_make_flag),
            {false, G#gain{reason = bag_full, msg = ?T("背包已满，请先整理背包")}};
        Err ->
            erase(role_item_make_flag),
            ?ERR("[~ts]获得物品时发生错误[Err:~w]，无法生成物品列表:~w", [Role#role.name, Err, ItemInfo]),
            {false, G#gain{reason = error_item, msg = ?T("错误的道具，无法增加")}}
    end;

%% 获得物品
%% Items = [#item{} | ..]
gl(G = #gain{label = items_to_bag, val = Items, flag = Flag}, Args = #role_gain_args{evts = Evts}, Role)
  when is_list(Items) ->
    case package:add_auto_overlap(Items, Role#role.p_bag) of
        {ok, NewPackage, RefItems, AddItems} ->
            Role1 = role_weekly:fire(Role, {add_recruit_or_crystal, Items}),
            Role2 = gift_trigger:fire(Role1, get_rune_lev, [{?artifact_item, Items}, {?gain_flag, Flag}]),
            NRole = Role2#role{p_bag = NewPackage, need_sync = ?true},
            put(role_gain_items, AddItems ++ get(role_gain_items)),
            EvtItems = to_gain_evt(Items, [], Flag),
            NewEvts = EvtItems ++ Evts,
            add_log_item(gain, Items),
            Refresh = {?package_type_bag, AddItems, [], RefItems},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            {ok, NRole, NewArgs};
        full ->
            {false, G#gain{reason = bag_full, msg = ?T("背包已满，增加物品失败")}};
        Err ->
            ?ERR("[~ts]获得物品时发生错误[Err:~w]，无法生成物品列表:~w", [Role#role.name, Err, Items]),
            {false, G#gain{reason = error_item, msg = ?T("错误的道具，无法增加")}}
    end;

%% Items :: [{BaseId, Bind, Num}]
gl(
    G = #gain{label = item_base_id_to_eqm_bag, val = ItemInfo, flag = Flag},
    Args = #role_gain_args{evts = Evts},
    Role = #role{}
 ) when is_list(ItemInfo) ->
    case package:add_auto_overlap(ItemInfo, Role#role.p_eqm) of
        {ok, NewPackage, RefItems, AddItems} ->
            Role1 = gift_trigger:fire(Role, holy_eqm, [{?holy_eqm_item, ItemInfo}, {?gain_flag, Flag}]),
            NRole = Role1#role{p_eqm = NewPackage, need_sync = ?true},
            put(role_gain_items, AddItems ++ get(role_gain_items)),
            EvtItems = to_gain_evt(ItemInfo, [], Flag),
            NewEvts = EvtItems ++ Evts,
            add_log_item(gain, ItemInfo),
            Refresh = {?package_type_eqm, AddItems, [], RefItems},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            case [I || I = #item{type = Type} <- AddItems, lists:member(Type, ?all_partner_holy_eqm_type)] of
                ItemsT = [_|_] ->
                    {ok, NRole, [G#gain{val = ItemsT}], NewArgs};
                _ ->
                    {ok, NRole, NewArgs}
            end;
        full ->
            {false, G#gain{reason = eqm_bag_full, msg = ?T("装备背包已满，增加物品失败")}};
        Err ->
            ?ERR("[~ts]获得物品时发生错误[Err:~w]，无法生成物品列表:~w", [Role#role.name, Err, ItemInfo]),
            {false, G#gain{reason = error_item, msg = ?T("错误的装备道具，无法增加")}}
    end;

gl(
    G = #gain{label = item_base_id_to_pet_bag, val = ItemInfo, flag = Flag},
    Args = #role_gain_args{evts = Evts},
    Role = #role{}
 ) when is_list(ItemInfo) ->
    case package:add_auto_overlap(ItemInfo, Role#role.pet_bag) of
        {ok, NewPackage, RefItems, AddItems} ->
            NRole = Role#role{pet_bag = NewPackage, need_sync = ?true},
            put(role_gain_items, AddItems ++ get(role_gain_items)),
            EvtItems = to_gain_evt(ItemInfo, [], Flag),
            NewEvts = EvtItems ++ Evts,
            add_log_item(gain, ItemInfo),
            Refresh = {?package_type_pet, AddItems, [], RefItems},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            {ok, NRole, NewArgs};
        full ->
            {false, G#gain{reason = pet_bag_full, msg = ?T("宠物背包已满，增加物品失败")}};
        Err ->
            ?ERR("[~ts]获得物品时发生错误[Err:~w]，无法生成物品列表:~w", [Role#role.name, Err, ItemInfo]),
            {false, G#gain{reason = error_item, msg = ?T("错误的宠物道具，无法增加")}}
    end;

%% 获得物品
%% Items = [#item{} | ..]
gl(G = #gain{label = items_to_pet_bag, val = Items, flag = Flag}, Args = #role_gain_args{evts = Evts}, Role)
    when is_list(Items) ->
    case package:add_auto_overlap(Items, Role#role.pet_bag) of
        {ok, NewPackage, RefItems, AddItems} ->
            NRole = Role#role{pet_bag = NewPackage, need_sync = ?true},
            put(role_gain_items, AddItems ++ get(role_gain_items)),
            EvtItems = to_gain_evt(Items, [], Flag),
            NewEvts = EvtItems ++ Evts,
            add_log_item(gain, Items),
            Refresh = {?package_type_pet, AddItems, [], RefItems},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            {ok, NRole, NewArgs};
        full ->
            {false, G#gain{reason = eqm_bag_full, msg = ?T("宠物背包已满，增加宠物道具失败")}};
        Err ->
            ?ERR("[~ts]获得物品时发生错误[Err:~w]，无法生成物品列表:~w", [Role#role.name, Err, Items]),
            {false, G#gain{reason = error_item, msg = ?T("错误的宠物道具，无法增加")}}
    end;

%% 获得物品
%% Items = [#item{} | ..]
gl(G = #gain{label = items_to_eqm_bag, val = Items, flag = Flag}, Args = #role_gain_args{evts = Evts}, Role)
    when is_list(Items) ->
    case package:add_auto_overlap(Items, Role#role.p_eqm) of
        {ok, NewPackage, RefItems, AddItems} ->
            Role1 = gift_trigger:fire(Role, holy_eqm, [{?holy_eqm_item, Items}, {?gain_flag, Flag}]),
            NRole = Role1#role{p_eqm = NewPackage, need_sync = ?true},
            put(role_gain_items, AddItems ++ get(role_gain_items)),
            EvtItems = to_gain_evt(Items, [], Flag),
            NewEvts = EvtItems ++ Evts,
            add_log_item(gain, Items),
            Refresh = {?package_type_eqm, AddItems, [], RefItems},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            {ok, NRole, NewArgs};
        full ->
            {false, G#gain{reason = eqm_bag_full, msg = ?T("背包已满，增加装备失败")}};
        Err ->
            ?ERR("[~ts]获得物品时发生错误[Err:~w]，无法生成物品列表:~w", [Role#role.name, Err, Items]),
            {false, G#gain{reason = error_item, msg = ?T("错误的装备，无法增加")}}
    end;

gl(
        G = #gain{label = item_base_id_to_home_bag, val = ItemInfo, flag = Flag},
        Args = #role_gain_args{evts = Evts},
        Role = #role{}
) when is_list(ItemInfo) ->
    case package:add_auto_overlap(ItemInfo, Role#role.p_home) of
        {ok, NewPackage, RefItems, AddItems} ->
            NRole = Role#role{p_home = NewPackage, need_sync = ?true},
            put(role_gain_items, AddItems ++ get(role_gain_items)),
            EvtItems = to_gain_evt(ItemInfo, [], Flag),
            NewEvts = EvtItems ++ Evts,
            add_log_item(gain, ItemInfo),
            Refresh = {?package_type_home, AddItems, [], RefItems},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            {ok, NRole, NewArgs};
        full ->
            {false, G#gain{reason = home_bag_full, msg = ?T("装备背包已满，增加物品失败")}};
        Err ->
            ?ERR("[~ts]获得物品时发生错误[Err:~w]，无法生成物品列表:~w", [Role#role.name, Err, ItemInfo]),
            {false, G#gain{reason = error_item, msg = ?T("错误的装备道具，无法增加")}}
    end;

%% 获得物品
%% Items = [#item{} | ..]
gl(G = #gain{label = items_to_home_bag, val = Items, flag = Flag}, Args = #role_gain_args{evts = Evts}, Role)
    when is_list(Items) ->
    case package:add_auto_overlap(Items, Role#role.p_home) of
        {ok, NewPackage, RefItems, AddItems} ->
            NRole = Role#role{p_home = NewPackage, need_sync = ?true},
            put(role_gain_items, AddItems ++ get(role_gain_items)),
            EvtItems = to_gain_evt(Items, [], Flag),
            NewEvts = EvtItems ++ Evts,
            add_log_item(gain, Items),
            Refresh = {?package_type_home, AddItems, [], RefItems},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            {ok, NRole, NewArgs};
        full ->
            {false, G#gain{reason = home_bag_full, msg = ?T("背包已满，增加家具失败")}};
        Err ->
            ?ERR("[~ts]获得物品时发生错误[Err:~w]，无法生成物品列表:~w", [Role#role.name, Err, Items]),
            {false, G#gain{reason = error_item, msg = ?T("错误的家具，无法增加")}}
    end;

%% 删除家具背包物品
%% ItemInfo = [{ItemId, non_neg_integer()}]
gl(
        L = #loss{label = home_item_id, val = ItemInfo, flag = _Flag},
        Args = #role_gain_args{evts = Evts},
        Role
) when is_list(ItemInfo) ->
    NewItemInfo = item_lib:merge(ItemInfo, []),
    case package:del(by_id, Role#role.p_home, NewItemInfo) of
        {ok, NewPackage, DelList, FreshList} ->
            LossItems = loss_items(NewItemInfo, DelList ++ FreshList, []),
            LogItems = merge_items(LossItems, util:get(role_loss_items, [])),
            put(role_loss_items, LogItems),
            EvtItems = to_loss_evt(LossItems, []),
            NewEvts = EvtItems ++ Evts,
            add_log_item(loss, LossItems),
            NewRole = Role#role{p_home = NewPackage, need_sync = ?true},
            Refresh = {?package_type_home, [], DelList, FreshList},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            {ok, NewRole, NewArgs};
        {false, Reason, FailItem} ->
            {false, L#loss{msg = Reason, val = [FailItem]}}
    end;

%% 删除装备背包物品
%% ItemInfo = [{ItemId, non_neg_integer()}]
gl(
    L = #loss{label = eqm_item_id, val = ItemInfo, flag = _Flag},
    Args = #role_gain_args{evts = Evts},
    Role
  ) when is_list(ItemInfo) ->
    NewItemInfo = item_lib:merge(ItemInfo, []),
    case package:del(by_id, Role#role.p_eqm, NewItemInfo) of
        {ok, NewPackage, DelList, FreshList} ->
            LossItems = loss_items(NewItemInfo, DelList ++ FreshList, []),
            LogItems = merge_items(LossItems, util:get(role_loss_items, [])),
            put(role_loss_items, LogItems),
            EvtItems = to_loss_evt(LossItems, []),
            NewEvts = EvtItems ++ Evts,
            add_log_item(loss, LossItems),
            NewRole = Role#role{p_eqm = NewPackage, need_sync = ?true},
            Refresh = {?package_type_eqm, [], DelList, FreshList},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            {ok, NewRole, NewArgs};
        {false, Reason, FailItem} ->
            {false, L#loss{msg = Reason, val = [FailItem]}}
    end;

%% 删除宠物背包物品
%% ItemInfo = [{ItemId, non_neg_integer()}]
gl(
    L = #loss{label = pet_item_id, val = ItemInfo, flag = _Flag},
    Args = #role_gain_args{evts = Evts},
    Role
) when is_list(ItemInfo) ->
    NewItemInfo = item_lib:merge(ItemInfo, []),
    case package:del(by_id, Role#role.pet_bag, NewItemInfo) of
        {ok, NewPackage, DelList, FreshList} ->
            LossItems = loss_items(NewItemInfo, DelList ++ FreshList, []),
            LogItems = merge_items(LossItems, util:get(role_loss_items, [])),
            put(role_loss_items, LogItems),
            EvtItems = to_loss_evt(LossItems, []),
            NewEvts = EvtItems ++ Evts,
            add_log_item(loss, LossItems),
            NewRole = Role#role{pet_bag = NewPackage, need_sync = ?true},
            Refresh = {?package_type_pet, [], DelList, FreshList},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            {ok, NewRole, NewArgs};
        {false, Reason, FailItem} ->
            {false, L#loss{msg = Reason, val = [FailItem]}}
    end;

%% 删除宠物背包物品
%% ItemInfo = [{ItemBaseId, non_neg_integer()}]
gl(
    L = #loss{label = pet_item_base_id, val = ItemInfo, flag = _Flag},
    Args = #role_gain_args{evts = Evts},
    Role
) when is_list(ItemInfo) ->
    NewItemInfo = item_lib:merge(ItemInfo, []),
    case package:del(by_base_id, Role#role.pet_bag, NewItemInfo) of
        {ok, NewPackage, DelList, FreshList} ->
            LossItems = NewItemInfo,
            LogItems = merge_items(LossItems, util:get(role_loss_items, [])),
            put(role_loss_items, LogItems),
            put(role_gain_item_del_flagcode, {1, LogItems}),
            EvtItems = to_loss_evt(LossItems, []),
            NewEvts = EvtItems ++ Evts,
            add_log_item(loss, LossItems),
            NewRole = Role#role{pet_bag = NewPackage, need_sync = ?true},
            Refresh = {?package_type_pet, [], DelList, FreshList},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            {ok, NewRole, NewArgs};
        {false, Reason, FailItem} ->
            {false, L#loss{msg = Reason, val = [FailItem]}}
    end;

%% 删除背包物品
%% ItemInfo = [{ItemId, non_neg_integer()}]
gl(
    L = #loss{label = item_id, val = ItemInfo, flag = Flag},
    Args = #role_gain_args{evts = Evts},
    Role
  ) when is_list(ItemInfo) ->
    NewItemInfo = item_lib:merge(ItemInfo, []),
    case package:del(by_id, Role#role.p_bag, NewItemInfo) of
        {ok, NewPackage, DelList, FreshList} ->
            LossItems = loss_items(NewItemInfo, DelList ++ FreshList, []),
            LogItems = merge_items(LossItems, util:get(role_loss_items, [])),
            put(role_loss_items, LogItems),
            put(role_gain_item_del_flagcode, {Flag, LogItems}),
            EvtItems = to_loss_evt(LossItems, []),
            NewEvts = EvtItems ++ Evts,
            add_log_item(loss, LossItems),
            NewRole = Role#role{p_bag = NewPackage, need_sync = ?true},
            Refresh = {?package_type_bag, [], DelList, FreshList},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            {ok, NewRole, NewArgs};
        {false, Reason, FailItem} ->
            {false, L#loss{msg = Reason, val = [FailItem]}}
    end;

%% 删除背包物品
%% ItemInfo = [{ItemBaseId, non_neg_integer()}]
gl(
    L = #loss{label = item_base_id, val = ItemInfo, flag = _Flag},
    Args = #role_gain_args{evts = Evts},
    Role
  ) when is_list(ItemInfo) ->
    NewItemInfo = item_lib:merge(ItemInfo, []),
    case package:del(by_base_id, Role#role.p_bag, NewItemInfo) of
        {ok, NewPackage, DelList, FreshList} ->
            LossItems = NewItemInfo,
            LogItems = merge_items(LossItems, util:get(role_loss_items, [])),
            put(role_loss_items, LogItems),
            put(role_gain_item_del_flagcode, {1, LogItems}),
            EvtItems = to_loss_evt(LossItems, []),
            NewEvts = EvtItems ++ Evts,
            add_log_item(loss, LossItems),
            NewRole = Role#role{p_bag = NewPackage, need_sync = ?true},
            Refresh = {?package_type_bag, [], DelList, FreshList},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            {ok, NewRole, NewArgs};
        {false, Reason, FailItem} ->
            {false, L#loss{msg = Reason, val = [FailItem]}}
    end;

%% 删除装备背包物品
%% ItemInfo = [{ItemBaseId, non_neg_integer()}]
gl(
    L = #loss{label = item_base_id_from_eqm, val = ItemInfo, flag = _Flag},
    Args = #role_gain_args{evts = Evts},
    Role
  ) when is_list(ItemInfo) ->
    NewItemInfo = item_lib:merge(ItemInfo, []),
    case package:del(by_base_id, Role#role.p_eqm, NewItemInfo) of
        {ok, NewPackage, DelList, FreshList} ->
            LossItems = NewItemInfo,
            LogItems = merge_items(LossItems, util:get(role_loss_items, [])),
            put(role_loss_items, LogItems),
            put(role_gain_item_del_flagcode, {1, LogItems}),
            EvtItems = to_loss_evt(LossItems, []),
            NewEvts = EvtItems ++ Evts,
            add_log_item(loss, LossItems),
            NewRole = Role#role{p_eqm = NewPackage, need_sync = ?true},
            Refresh = {?package_type_eqm, [], DelList, FreshList},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            {ok, NewRole, NewArgs};
        {false, Reason, FailItem} ->
            {false, L#loss{msg = Reason, val = [FailItem]}}
    end;

%% 删除家具背包物品
%% ItemInfo = [{ItemBaseId, non_neg_integer()}]
gl(
        L = #loss{label = item_base_id_from_home, val = ItemInfo, flag = _Flag},
        Args = #role_gain_args{evts = Evts},
        Role
) when is_list(ItemInfo) ->
    NewItemInfo = item_lib:merge(ItemInfo, []),
    case package:del(by_base_id, Role#role.p_home, NewItemInfo) of
        {ok, NewPackage, DelList, FreshList} ->
            LossItems = NewItemInfo,
            LogItems = merge_items(LossItems, util:get(role_loss_items, [])),
            put(role_loss_items, LogItems),
            put(role_gain_item_del_flagcode, {1, LogItems}),
            EvtItems = to_loss_evt(LossItems, []),
            NewEvts = EvtItems ++ Evts,
            add_log_item(loss, LossItems),
            NewRole = Role#role{p_home = NewPackage, need_sync = ?true},
            Refresh = {?package_type_home, [], DelList, FreshList},
            NewArgs = update_gl_refresh({refresh_items, Refresh}, Args#role_gain_args{evts = NewEvts}),
            {ok, NewRole, NewArgs};
        {false, Reason, FailItem} ->
            {false, L#loss{msg = Reason, val = [FailItem]}}
    end;

%% 直接使用道具
gl(G = #gain{label = use_item, val = Val, flag = Flag}, Args = #role_gain_args{evts = Evts}, Role) ->
    Item =
    case Val of
        #item{} -> Val;
        {ItemBid, Bind, Num} -> #item{base_id = ItemBid, bind = Bind, quantity = Num}
    end,
    case item_use:use_not_loss(Role, Item, [{source, Flag}]) of
        {ok, NewRole} ->
            EvtItems = to_gain_evt(Item),
            NewEvts = EvtItems ++ Evts,
            add_log_item(gain, Item),
            {ok, NewRole, Args#role_gain_args{evts = NewEvts}};
        {ok, _, NewRole} ->
            EvtItems = to_gain_evt(Item),
            NewEvts = EvtItems ++ Evts,
            add_log_item(gain, Item),
            {ok, NewRole, Args#role_gain_args{evts = NewEvts}};
        {false, Msg} ->
            {false, G#gain{msg = Msg}}
    end;

%% 神格
gl(
    G = #gain{label = hero_soul, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{hero_soul = AllPoint}}
) ->
    Gains = [G],
    NewAssets = Assets#assets{hero_soul = min(AllPoint + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_hero_soul, Val),
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
    add_log_item(gain, {?assets_hero_soul, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = hero_soul, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{hero_soul = AllPoint}}
) ->
    case AllPoint >= Val of
        true ->
            NewAssets = Assets#assets{hero_soul = AllPoint - Val},
            NewRole = Role#role{assets = NewAssets},
            NewEvts = [#evt_loss_hero_soul{val = Val} | Evts],
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = NewEvts}),
            Count = var:get_list_val(NewRole, acc, ?var_loss_assets, ?assets_hero_soul, 0),
            NewRole2 = var:set_list_val(NewRole, acc, ?var_loss_assets, ?assets_hero_soul, Count + Val),
            add_log_item(loss, {?assets_hero_soul, Val}),
            {ok, NewRole2, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("神格不足"), own_val = AllPoint}}
    end;

%% 天梯积分
gl(
        G = #gain{label = sky_coin, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{sky_coin = SkyCoin}}
) ->
    Gains = [G],
    NewAssets = Assets#assets{sky_coin = min(SkyCoin + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_sky_coin, Val),
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
    add_log_item(gain, {?assets_sky_coin, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
        L = #loss{label = sky_coin, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{sky_coin = SkyCoin}}
) ->
    case SkyCoin >= Val of
        true ->
            NewAssets = Assets#assets{sky_coin = SkyCoin - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
            add_log_item(loss, {?assets_sky_coin, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("天梯积分不足"), own_val = SkyCoin}}
    end;

%% 召唤积分
gl(
    G = #gain{label = recruit_hero, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{recruit_hero = RecruitHero, acc_recruit_hero = AccRecruitHero}}
) ->
    Gains = [G],
    NewAssets = Assets#assets{recruit_hero = min(RecruitHero + Val, ?gain_max_int), acc_recruit_hero = AccRecruitHero + Val},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_recruit_hero, Val),
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
    add_log_item(gain, {?assets_recruit_hero, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = recruit_hero, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{recruit_hero = RecruitHero}}
) ->
    case RecruitHero >= Val of
        true ->
            NewAssets = Assets#assets{recruit_hero = RecruitHero - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
            add_log_item(loss, {?assets_recruit_hero, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("召唤积分不足"), own_val = RecruitHero}}
    end;

%% 星命卡牌
gl(
        G = #gain{label = predict_point, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{predict_point = PredictPoint}}
) ->
    Gains = [G],
    NewAssets = Assets#assets{predict_point = min(PredictPoint + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_predict_point, Val),
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
    add_log_item(gain, {?assets_predict_point, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
        L = #loss{label = predict_point, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{predict_point = PredictPoint}}
) ->
    case PredictPoint >= Val of
        true ->
            NewAssets = Assets#assets{predict_point = PredictPoint - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
            add_log_item(loss, {?assets_predict_point, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("星命卡牌不足"), own_val = PredictPoint}}
    end;

%% 先知结晶
gl(
        G = #gain{label = recruithigh_hero, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{recruithigh_hero = RecruitHero}}
) ->
    Gains = [G],
    NewAssets = Assets#assets{recruithigh_hero = min(RecruitHero + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_recruithigh_hero, Val),
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
    add_log_item(gain, {?assets_recruithigh_hero, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
        L = #loss{label = recruithigh_hero, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{recruithigh_hero = RecruitHero}}
) ->
    case RecruitHero >= Val of
        true ->
            NewAssets = Assets#assets{recruithigh_hero = RecruitHero - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
            add_log_item(loss, {?assets_recruithigh_hero, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("先知结晶不足"), own_val = RecruitHero}}
    end;

%% 远征勋章
gl(
        G = #gain{label = expedition_medal, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{expedition_medal = ExpeditionMedal}}
) ->
    Gains = [G],
    NewAssets = Assets#assets{expedition_medal = min(ExpeditionMedal + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_expedition_medal, Val),
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
    add_log_item(gain, {?assets_expedition_medal, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
        L = #loss{label = expedition_medal, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{expedition_medal = ExpeditionMedal}}
) ->
    case ExpeditionMedal >= Val of
        true ->
            NewAssets = Assets#assets{expedition_medal = ExpeditionMedal - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
            add_log_item(loss, {?assets_expedition_medal, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("远征勋章不足"), own_val = ExpeditionMedal}}
    end;

%% 精英之徽
gl(
        G = #gain{label = elite_coin, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{elite_coin = EliteCoin}}
) ->
    Gains = [G],
    NewAssets = Assets#assets{elite_coin = min(EliteCoin + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_elite_coin, Val),
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
    add_log_item(gain, {?assets_elite_coin, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
        L = #loss{label = elite_coin, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{elite_coin = EliteCoin}}
) ->
    case EliteCoin >= Val of
        true ->
            NewAssets = Assets#assets{elite_coin = EliteCoin - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
            add_log_item(loss, {?assets_elite_coin, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("精英之徽不足"), own_val = EliteCoin}}
    end;

%% 神装碎片
gl(
        G = #gain{label = holy_eqm_coin, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{holy_eqm_coin = HolyEqmCoin}}
) ->
    Gains = [G],
    NewAssets = Assets#assets{holy_eqm_coin = min(HolyEqmCoin + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_holy_eqm_coin, Val),
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
    add_log_item(gain, {?assets_holy_eqm_coin, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
        L = #loss{label = holy_eqm_coin, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{holy_eqm_coin = HolyEqmCoin}}
) ->
    case HolyEqmCoin >= Val of
        true ->
            NewAssets = Assets#assets{holy_eqm_coin = HolyEqmCoin - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
            add_log_item(loss, {?assets_holy_eqm_coin, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("神装碎片不足"), own_val = HolyEqmCoin}}
    end;

%% 皮肤碎片
gl(
    G = #gain{label = skin_debris, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{skin_debris = SkinDebris}}
) ->
    Gains = [G],
    NewAssets = Assets#assets{skin_debris = min(SkinDebris + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_skin_debris, Val),
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
    add_log_item(gain, {?assets_skin_debris, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
    L = #loss{label = skin_debris, val = Val},
    Args = #role_gain_args{evts = Evts},
    Role = #role{assets = Assets = #assets{skin_debris = SkinDebris}}
) ->
    case SkinDebris >= Val of
        true ->
            NewAssets = Assets#assets{skin_debris = SkinDebris - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
            add_log_item(loss, {?assets_skin_debris, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("皮肤碎片不足"), own_val = SkinDebris}}
    end;

%% 跨服竞技声望
gl(
        G = #gain{label = cluster_coin, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{cluster_coin = ClusterCoin}}
) ->
    Gains = [G],
    NewAssets = Assets#assets{cluster_coin = min(ClusterCoin + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_cluster_coin, Val),
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
    add_log_item(gain, {?assets_cluster_coin, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
        L = #loss{label = cluster_coin, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{cluster_coin = ClusterCoin}}
) ->
    case ClusterCoin >= Val of
        true ->
            NewAssets = Assets#assets{cluster_coin = ClusterCoin - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
            add_log_item(loss, {?assets_cluster_coin, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("勇者印记不足"), own_val = ClusterCoin}}
    end;

%% 家园币
gl(
        G = #gain{label = home_coin, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{home_coin = HomeCoin}}
) ->
    Gains = [G],
    NewAssets = Assets#assets{home_coin = min(HomeCoin + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_home_coin, Val),
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
    add_log_item(gain, {?assets_home_coin, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
        L = #loss{label = home_coin, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{home_coin = HomeCoin}}
) ->
    case HomeCoin >= Val of
        true ->
            NewAssets = Assets#assets{home_coin = HomeCoin - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
            add_log_item(loss, {?assets_home_coin, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("家园币不足"), own_val = HomeCoin}}
    end;

%% 烈阳晶石
gl(
        G = #gain{label = hallow_refine, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{hallow_refine = HomeCoin}}
) ->
    Gains = [G],
    NewAssets = Assets#assets{hallow_refine = min(HomeCoin + Val, ?gain_max_int)},
    NewRole0 = Role#role{assets = NewAssets},
    NewRole = var:add_list_val(NewRole0, day, ?var_day_assets, ?assets_hallow_refine, Val),
    NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
    add_log_item(gain, {?assets_hallow_refine, Val}),
    {ok, NewRole, Gains, NewArgs};
gl(
        L = #loss{label = hallow_refine, val = Val},
        Args = #role_gain_args{evts = Evts},
        Role = #role{assets = Assets = #assets{hallow_refine = HomeCoin}}
) ->
    case HomeCoin >= Val of
        true ->
            NewAssets = Assets#assets{hallow_refine = HomeCoin - Val},
            NewRole = Role#role{assets = NewAssets},
            NewArgs = update_gl_refresh(assets, Args#role_gain_args{evts = Evts}),
            add_log_item(loss, {?assets_hallow_refine, Val}),
            {ok, NewRole, NewArgs};
        false ->
            {false, L#loss{reason = no, msg = ?T("家园币不足"), own_val = HomeCoin}}
    end;

%%成就点
gl(
    G = #gain{label = feat_point, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{feat_point = FeatValue}}
) ->
  Gains = [G],
  NewAssets = Assets#assets{feat_point = min(FeatValue + Val, ?gain_max_int)},
  NewRole = Role#role{assets = NewAssets},
  VarRole = var:add_var(NewRole, acc, ?var_feat_point, Val, 0),
  NewArgs = update_gl_refresh(assets, Args#role_gain_args{}),
  add_log_item(gain, {?assets_feat_point, Val}),
  {ok, VarRole, Gains, NewArgs};
gl(
    L = #loss{label = feat_point, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{feat_point = FeatValue}}
) ->
  case FeatValue >= Val of
    true ->
      NewAssets = Assets#assets{feat_point = FeatValue - Val},
      NewRole = Role#role{assets = NewAssets},
      NewArgs = update_gl_refresh(assets, Args),
      add_log_item(loss, {?assets_feat_point, Val}),
      {ok, NewRole, NewArgs};
    false ->
      {false, L#loss{reason = no, own_val = FeatValue}}
  end;

%% 增加VIP经验
gl(
    G = #gain{label = triple_rebate, val = Val},
    Args = #role_gain_args{},
    Role = #role{assets = Assets = #assets{triple_rebate = TripleRebate}}
) ->
    Gains = [G],
    NewTripleRebate = min(TripleRebate + Val, ?gain_max_int),
    NewAssets =  Assets#assets{triple_rebate = NewTripleRebate},
    NewRole = Role#role{assets = NewAssets},
    NewArgs = update_gl_refresh(assets, Args),
    {ok, NewRole, Gains, NewArgs};

%% 市场购买处理
gl(
        G = #loss{label = buy_from_market},
        _Args,
        _Role
) ->
    {false, G#loss{msg = ?T("无法购买")}};
%%gl(
%%    G = #loss{label = buy_from_market, val = ItemInfo},
%%    Args = #role_gain_args{log_name = LogName},
%%    Role
%% ) ->
%%    case market_gold:buy_list(Role, ItemInfo, LogName) of
%%        {ok, NRole} ->
%%            {ok, NRole, Args};
%%        {false, Msg} ->
%%            {false, G#loss{msg = Msg}};
%%        _ ->
%%            {false, G}
%%    end;

gl(GL, Args, Role) ->
    ?ERR("[~ts]错误损益数据[GL:~w][Args:~w]", [Role#role.name, GL, Args]),
    {false, GL}.

to_gain_evt(_, _, change) ->  %% 若是角色内部替换的物品（如装备卸下），则不触发
    [];
to_gain_evt(_, _, partner_decompose) ->  %% 若是角色分解获得的物品，则不触发
    [];
to_gain_evt(_, _, partner_star) ->  %% 英雄升星被当材料获得的物品，则不触发
    [];
to_gain_evt(I, Acc, _Flag) ->
    to_gain_evt(I, Acc).

%% 转换为添加事件
-spec to_gain_evt(Items, Acc) -> Acc when
        Items :: [#item{} | {BaseId, Bind, Num} | {BaseId, Num}],
        Acc :: list(),
        BaseId :: integer(),
        Bind :: 0 | 1,
        Num :: non_neg_integer().

to_gain_evt([], Acc) ->
    Acc;
to_gain_evt([I | T], Acc) ->
    case to_gain_evt(I) of
        [Evt] ->
            to_gain_evt(T, [Evt | Acc]);
        _ ->
            to_gain_evt(T, Acc)
    end;
to_gain_evt(I, _Acc) ->
    to_gain_evt(I).
to_gain_evt(#item{base_id = BaseId, quantity = Num}) ->
    [#evt_get_item{base_id = BaseId, num = Num}];
to_gain_evt({BaseId, _Bind, Num}) ->
    [#evt_get_item{base_id = BaseId, num = Num}];
to_gain_evt({BaseId, Num}) ->
    [#evt_get_item{base_id = BaseId, num = Num}];
to_gain_evt(_Unkown) -> [].

%% 转换为扣除事件
-spec to_loss_evt(Items, Acc) -> Acc when
        Items :: [#item{}],
        Acc :: list().

to_loss_evt([], Acc) ->
    Acc;
to_loss_evt([I | T], Acc) ->
    case to_loss_evt(I) of
        [Evt] ->
            to_loss_evt(T, [Evt | Acc]);
        _ ->
            to_loss_evt(T, Acc)
    end;
to_loss_evt(I, _Acc) ->
    to_loss_evt(I).

to_loss_evt(#item{base_id = BaseId, quantity = Num}) ->
    [#evt_del_item{base_id = BaseId, num = Num}];
to_loss_evt(_Unkown) -> [].

%% 计算扣除物品信息
loss_items([], _DelL, L) -> L;
loss_items([{Id, Num} | T], DelL, L) ->
    case lists:keyfind(Id, #item.id, DelL) of
        #item{base_id = BaseId} -> loss_items(T, DelL, [{BaseId, Num} | L]);
        _ -> loss_items(T, DelL, L)
    end.

%% 合并物品
merge_items([], Items) -> Items;
merge_items([{BaseId, Num} | T], Items) ->
    NewItems = case lists:keyfind(BaseId, 1, Items) of
        {_, Num1} -> lists:keyreplace(BaseId, 1, Items, {BaseId, Num + Num1});
        _ -> [{BaseId, Num} | Items]
    end,
    merge_items(T, NewItems).

%% 日志道具信息
add_log_item(_Label, []) -> ok;
add_log_item(Label, [I | T]) ->
    add_log_item(Label, I),
    add_log_item(Label, T);
add_log_item(Label, {BaseId, Num}) ->
    put(role_gain_log_items, [{Label, BaseId, Num} | get(role_gain_log_items)]);
add_log_item(Label, {BaseId, _, Num}) ->
    put(role_gain_log_items, [{Label, BaseId, Num} | get(role_gain_log_items)]);
add_log_item(Label, #item{base_id = BaseId, quantity = Num}) ->
    put(role_gain_log_items, [{Label, BaseId, Num} | get(role_gain_log_items)]);
add_log_item(_Label, _) -> skip.


%% @doc 依据道具的类型进不同的背包
preprocess_items(List, Role, DoOpts) ->
    preprocess_items_(List, Role, DoOpts, []).

preprocess_items_(_, _Role, _DoOpts, {false, G}) ->
    {false, G};
preprocess_items_([], _Role, _DoOpts, List) ->
    {List1, List2} = lists:partition(fun(#loss{label = buy_from_market}) -> true;(_) -> false end, List),
    NewList = case List1 of 
        [] -> List2;
        [G] -> List2 ++ [G];
        [G | _] -> List2 ++ [G#loss{val = lists:flatten([G1#loss.val || G1 <- List1])}] %% 市场购买合成一项处理
    end,
    {ok, lists:reverse(NewList)};
preprocess_items_([G = #gain{label = red_gold} | T], Role, DoOpts, NewList) ->
    New = [G#gain{label = gold} | NewList],
    preprocess_items_(T, Role, DoOpts, New);
preprocess_items_([G = #loss{label = red_gold} | T], Role, DoOpts, NewList) ->
    New = [G#loss{label = gold} | NewList],
    preprocess_items_(T, Role, DoOpts, New);
preprocess_items_([G = #loss{label = red_gold_or_gold} | T], Role, DoOpts, NewList) ->
    New = [G#loss{label = gold} | NewList],
    preprocess_items_(T, Role, DoOpts, New);
preprocess_items_([G = #gain{label = item_base_id, val = Val} | T], Role, DoOpts, NewList) ->
    New = to_classify_items(Val, G, NewList),
    preprocess_items_(T, Role, DoOpts, New);
preprocess_items_([G = #gain{label = items, val = Val} | T], Role, DoOpts, NewList) ->
    New = to_classify_items(Val, G, NewList),
    preprocess_items_(T, Role, DoOpts, New);
preprocess_items_([G = #loss{label = item_base_id, val = Val} | T], Role, DoOpts = #gain_loss_opts{is_auto_buy = ?true}, NewList) ->
    New = check_auto_buy(Val, G, Role, NewList),
    preprocess_items_(T, Role, DoOpts, New);
preprocess_items_([G = #loss{label = item_base_id, val = Val} | T], Role, DoOpts = #gain_loss_opts{is_auto_buy = {Type}}, NewList) ->
    New = check_auto_exchange(Val, G, Role, Type, NewList),
    preprocess_items_(T, Role, DoOpts, New);
preprocess_items_([G | T], Role, DoOpts, NewList) ->
    preprocess_items_(T, Role, DoOpts, [G | NewList]).

%% 自动购买处理
check_auto_buy([], _G, _Role, List) ->
    List;
check_auto_buy([{BaseId, Num} | T], G, Role, List) ->
    case item_data:get(BaseId) of
        #item_base{gain_type = ?item_gain_type_to_partner_eqm} ->
            check_auto_buy(T, G, Role, [G#loss{label = item_base_id_from_eqm, val = [{BaseId, Num}]} | List]);
        _ ->
            {_Items, HasNum} = package:count(by_base_id, BaseId, Role#role.p_bag),
            if 
                HasNum >= Num ->
                    check_auto_buy(T, G, Role, [G#loss{val = [{BaseId, Num}]} | List]);
                HasNum > 0 ->
                    check_auto_buy(T, G, Role, [G#loss{val = [{BaseId, HasNum}]}, G#loss{label = buy_from_market, val = [{BaseId, Num - HasNum}]} | List]);
                true -> %% 不足从市场扣除
                    check_auto_buy(T, G, Role, [G#loss{label = buy_from_market, val = [{BaseId, Num}]} | List]) 
            end 
    end.

%% 自动兑换处理
check_auto_exchange([], _G, _Role, _Type, List) ->
    List;
check_auto_exchange([{BaseId, Num} | T], G, Role, Type, List) ->
    case item_data:get(BaseId) of
        #item_base{gain_type = ?item_gain_type_to_partner_eqm} ->
            check_auto_exchange(T, G, Role, Type, [G#loss{label = item_base_id_from_eqm, val = [{BaseId, Num}]} | List]);
        _ ->
            L = exchange_data:list_by_type(Type),
            case lists:keyfind(BaseId, #exchange_data.item_bid, L) of 
                #exchange_data{pay_type = PayType, price = Price} ->
                    {_Items, HasNum} = package:count(by_base_id, BaseId, Role#role.p_bag),
                    if 
                        HasNum >= Num ->
                            check_auto_exchange(T, G, Role, Type, [G#loss{val = [{BaseId, Num}]} | List]);
                        HasNum > 0 ->
                            check_auto_exchange(T, G, Role, Type, [G#loss{val = [{BaseId, HasNum}]}, G#loss{label = PayType, val = (Num - HasNum) * Price} | List]);
                        true -> %% 不足从市场扣除
                            check_auto_exchange(T, G, Role, Type, [G#loss{label = PayType, val = Num * Price} | List]) 
                    end;
                _ ->
                    check_auto_exchange(T, G, Role, Type, [G#loss{val = [{BaseId, Num}]} | List]) 
            end
    end.
    

to_classify_items([], _G, List) ->
    List;
to_classify_items([I | T], G, List) ->
    {ItemBid, Val} =
    case I of
        #item{base_id = Bid, quantity = Q} -> {Bid, Q};
        {Bid,_,V} -> {Bid,V};
        {Bid, V} -> {Bid, V}
    end,
    case item_data:get(ItemBid) of
        #item_base{gain_type = ?item_gain_type_to_bag} ->
            to_classify_items(T, G, [G#gain{label = new_label(G#gain.label), val = [I]} | List]);
        #item_base{gain_type = GainType = ?item_gain_type_to_partner_eqm} ->
            to_classify_items(T, G, [G#gain{label = new_label(GainType, G#gain.label), val = [I]} | List]);
        #item_base{gain_type = GainType = ?item_gain_type_to_pet_bag} ->
            to_classify_items(T, G, [G#gain{label = new_label(GainType, G#gain.label), val = [I]} | List]);
        #item_base{gain_type = GainType = ?item_gain_type_to_home_bag} ->
            to_classify_items(T, G, [G#gain{label = new_label(GainType, G#gain.label), val = [I]} | List]);
        #item_base{gain_type = ?item_gain_type_to_assets} ->
            case item_data:assets_code2atom(ItemBid) of
                undefined ->
                    ?ERR("道具数值信息有误:~w", [I]),
                    {false, G};
                Atom ->
                    to_classify_items(T, G, [G#gain{label = Atom, val = Val} | List])
            end;
        #item_base{gain_type = ?item_gain_type_to_use} ->
            to_classify_items(T, G, [G#gain{label = use_item, val = I} | List]);
        #item_base{gain_type = ?item_gain_type_to_holiday} ->
            to_classify_items(T, G, [G#gain{label = holiday_item, val = {ItemBid, Val}} | List]);
        _Data ->
            ?ERR("不存在的道具数据信息:~w==~w", [I, _Data]),
            {false, G}
    end.

new_label(item_base_id) -> item_base_id_to_bag;
new_label(items) -> items_to_bag.
new_label(?item_gain_type_to_partner_eqm, item_base_id) -> item_base_id_to_eqm_bag;
new_label(?item_gain_type_to_partner_eqm, items) -> items_to_eqm_bag;
new_label(?item_gain_type_to_pet_bag, item_base_id) -> item_base_id_to_pet_bag;
new_label(?item_gain_type_to_pet_bag, items) -> items_to_pet_bag;
new_label(?item_gain_type_to_home_bag, item_base_id) -> item_base_id_to_home_bag;
new_label(?item_gain_type_to_home_bag, items) -> items_to_home_bag;
new_label(_GainType, Label) -> new_label(Label).

get_next_lev(Role = #role{lev = Lev}, Exp) ->
    {NewLev, NewExp} = get_next_lev_2(Lev, Exp),
    {ok, {NewLev, NewExp}, Role}.

%% 获取下一等级
get_next_lev_2(Lev, Exp) ->
    case Lev >= ?max_lev of
        true ->
            {?max_lev, 0};
        _ ->
            case Exp - role_career_data:get_exp(Lev) of
                RestExp when RestExp < 0 -> {Lev, Exp};
                RestExp when RestExp == 0 -> {Lev + 1, RestExp};
                RestExp -> get_next_lev_2(Lev + 1, RestExp)
            end
    end.

%% 推送资产不足信息
gl_fail(_Role, _Loss, #gain_loss_opts{need_notify_fail_item = no}) ->
    ok;
gl_fail(Role = #role{pid = RolePid}, #loss{label = item_base_id, val = [{Bid, Num} | _]}, #gain_loss_opts{need_notify_fail_item = true}) ->
    {_, HasNum} = package:count(by_base_id, Bid, Role#role.p_bag),
    role:pack_send(proxy, RolePid, 12745, {Bid, Num, HasNum});
gl_fail(#role{pid = RolePid}, #loss{label = gold}, _Opt) ->
    notice:alert({role_pid, RolePid}, ?T("钻石不足"));
gl_fail(#role{pid = RolePid}, #loss{label = Label, val = NeedVal, own_val = OwnVal}, _Opt) when is_integer(NeedVal) ->
    Code = item_data:assets_atom2code(Label),
    case Code > 0 of
        true ->
            role:pack_send(proxy, RolePid, 12745, {Code, NeedVal, OwnVal});
        _ ->
            ok
    end;
gl_fail(_Role, _GL, _Opt) -> ok.

%% 去除飘字
gl_fail_no_notice(Loss = #loss{}, #gain_loss_opts{need_notify_fail_item = true}) ->
    Loss#loss{msg = <<>>};
gl_fail_no_notice(L, _) ->
    L.

%% @doc 根据提示类型，提示损益信息
-spec gain_notice(#role{}, #gain_loss_opts{}, #gain_loss_opts{}) -> ok.
gain_notice(_Role, #gain_loss_opts{return_gl = GL}, #gain_loss_opts{type = ?gain_notice_show}) ->
    notice:assets(GL),
    ok;
gain_notice(Role, #gain_loss_opts{return_gl = GL}, NoticeOpt) ->
    Msg = format:gain_text(GL, NoticeOpt, Role),
    case Msg of
        <<>> -> skip;
        _ ->
            SayMsgData = say:pack_speak(Role, {?say_channel_sys, 1, Msg}),
            role:pack_send(12761, SayMsgData),
            notice:alert(Role, Msg)
    end,
    ok.

%% 自动出售装备
check_auto_sell_eqm(_, []) -> ok;
check_auto_sell_eqm([], _) -> ok;
check_auto_sell_eqm([#item{id = Id, base_id = Bid, quality = Quality} | T], StarL) ->
    ?DEBUG("auto_sell_eqm_list=========bid:~w star:~w, L:~w", [Bid, item_data:eqm_star(Bid), StarL]),
    case lists:member(Quality + 1, StarL) of 
        true ->
            put(auto_sell_eqm_list, [{Id, Bid, 1} | util:get(auto_sell_eqm_list, [])]),
            check_auto_sell_eqm(T, StarL);
        _ ->
            check_auto_sell_eqm(T, StarL)
    end.
