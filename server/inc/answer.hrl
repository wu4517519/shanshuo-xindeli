%%----------------------------------------------------
%  答题
%% @author liufenglin
%%----------------------------------------------------

-define(M_ANSWER, 1).  %% 组队副本基础数据版本号

%% 答题状态
-define(m_answer_none, 0).  %% 未答题
-define(m_answer_wrong, 1).  %% 答错
-define(m_answer_right, 2).  %% 答对

%% 答题积分
-define(answer_right_score, 10).  %% 答对得分
-define(answer_wrong_score, 0).  %% 答错得分

%% 答题模块数据
-record(m_answer, {
    var = ?M_ANSWER     %% 版本号
    ,status = 0         %% 状态
    ,order = 1          %% 当前答题序号
    ,question = []      %% 问题 {order, question_id, status}
    ,answer_time = 0    %% 开始答题时间
    ,start_time = 0     %% 开始时间
    ,end_time = 0       %% 结束时间
    ,award_list = []    %% 答题奖励
    ,use_help = 0       %% 已使用求助次数
    ,score = 0          %% 答题分数
    ,max_con_right = 0  %% 最大连对数
    ,con_right = 0      %% 当前连对数
}).