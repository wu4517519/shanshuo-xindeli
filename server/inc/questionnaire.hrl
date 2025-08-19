%%----------------------------------------------------
%  调查问卷
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(questionnaire_status_none, 0).          %% 未答题
-define(questionnaire_status_award, 1).         %% 已答题, 未领取奖励
-define(questionnaire_status_finish, 2).        %% 已领取奖励


%% 问卷总表
-record(questionnaire_total, {
    id = 0            %% 问卷ID
    ,title = <<>>     %% 问卷标题
    ,memo = <<>>      %% 备注
    ,guide = 0        %% 引导页可见(0:否 1:是)
    ,welcome = 0      %% 欢迎页可见(0:否 1:是)
    ,start_time = 0   %% 活动开始时间
    ,end_time = 0     %% 活动结束时间
    ,mail_title = <<>>    %% 邮件标题
    ,mail_content = <<>>  %% 邮件内容
    ,rewards = []     %% 奖励内容
    ,min_lev = 0          %% 等级最小值要求
    ,max_lev = 0          %% 等级最大值要求
    ,recharge_min = 0 %% 充值最小值要求
    ,recharge_max = 0 %% 充值最大值要求
}).

%% 答题表
-record(questionnaire, {
    id = 0                  %% ID
    ,title = <<>>           %% 标题
    ,sort = 0               %% 排序
    ,topic_type = 0         %% 题目类型
    ,specific_type = 0      %% 题目类型
    ,must = 0               %% 是否必填(0:否 1:是）
    ,option = <<>>          %% 选项
    ,jump = 0               %% 跳转状态(0:否 1:是)
    ,topic = 0              %% 被跳转目标
    ,option_list = <<>>     %% 目标选项
}).
