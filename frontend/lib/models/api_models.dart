class AccessTokenResponse {
  const AccessTokenResponse({
    required this.accessToken,
    required this.tokenType,
    required this.expiresIn,
  });

  final String accessToken;
  final String tokenType;
  final int expiresIn;

  factory AccessTokenResponse.fromJson(Map<String, dynamic> json) {
    return AccessTokenResponse(
      accessToken: json['access_token'] as String,
      tokenType: json['token_type'] as String,
      expiresIn: (json['expires_in'] as num).toInt(),
    );
  }
}

class SignupAcceptedResponse {
  const SignupAcceptedResponse({required this.status});

  final String status;

  factory SignupAcceptedResponse.fromJson(Map<String, dynamic> json) {
    return SignupAcceptedResponse(
      status: json['status']?.toString() ?? 'EMAIL_CONFIRMATION_REQUIRED',
    );
  }
}

class ScoreBreakdown {
  const ScoreBreakdown({
    required this.scoreVersion,
    required this.baseScore,
    required this.inactivityPenalty,
    required this.onboardingBioBonus,
    required this.onboardingBioCap,
    required this.onboardingProjectBonus,
    required this.onboardingProjectCap,
    required this.projectBonus,
    required this.projectCap,
    required this.portfolioUpdateBonus,
    required this.portfolioUpdateCap,
    required this.certificationBonus,
    required this.certificationCap,
    required this.peerDelta,
    required this.peerBonusCap,
    required this.totalScore,
  });

  final int scoreVersion;
  final double baseScore;
  final double inactivityPenalty;
  final double onboardingBioBonus;
  final double onboardingBioCap;
  final double onboardingProjectBonus;
  final double onboardingProjectCap;
  final double projectBonus;
  final double projectCap;
  final double portfolioUpdateBonus;
  final double portfolioUpdateCap;
  final double certificationBonus;
  final double certificationCap;
  final double peerDelta;
  final double peerBonusCap;
  final double totalScore;

  factory ScoreBreakdown.fromJson(Map<String, dynamic> json) {
    return ScoreBreakdown(
      scoreVersion: (json['score_version'] as num?)?.toInt() ?? 1,
      baseScore: (json['base_score'] as num?)?.toDouble() ?? 50.0,
      inactivityPenalty: (json['inactivity_penalty'] as num?)?.toDouble() ?? 0.0,
      onboardingBioBonus: (json['onboarding_bio_bonus'] as num?)?.toDouble() ?? 0.0,
      onboardingBioCap: (json['onboarding_bio_cap'] as num?)?.toDouble() ?? 5.0,
      onboardingProjectBonus:
          (json['onboarding_project_bonus'] as num?)?.toDouble() ?? 0.0,
      onboardingProjectCap:
          (json['onboarding_project_cap'] as num?)?.toDouble() ?? 0.0,
      projectBonus: (json['project_bonus'] as num?)?.toDouble() ?? 0.0,
      projectCap: (json['project_cap'] as num?)?.toDouble() ?? 20.0,
      portfolioUpdateBonus:
          (json['portfolio_update_bonus'] as num?)?.toDouble() ?? 0.0,
      portfolioUpdateCap:
          (json['portfolio_update_cap'] as num?)?.toDouble() ?? 0.0,
      certificationBonus:
          (json['certification_bonus'] as num?)?.toDouble() ?? 0.0,
      certificationCap: (json['certification_cap'] as num?)?.toDouble() ?? 10.0,
      peerDelta: (json['peer_delta'] as num?)?.toDouble() ?? 0.0,
      peerBonusCap: (json['peer_bonus_cap'] as num?)?.toDouble() ?? 10.0,
      totalScore: (json['total_score'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class ConsentRecord {
  const ConsentRecord({
    required this.key,
    required this.accepted,
    required this.recordedAt,
  });

  final String key;
  final bool accepted;
  final DateTime? recordedAt;
}

class BioAnalysis {
  const BioAnalysis({
    required this.strengthRoles,
    required this.interestProjects,
    required this.collaborationStyles,
    required this.keywords,
  });

  final List<String> strengthRoles;
  final List<String> interestProjects;
  final List<String> collaborationStyles;
  final List<String> keywords;

  factory BioAnalysis.fromJson(Map<String, dynamic> json) {
    List<String> strList(String key) =>
        (json[key] as List<dynamic>? ?? const []).map((e) => e.toString()).toList();
    return BioAnalysis(
      strengthRoles: strList('strength_roles'),
      interestProjects: strList('interest_projects'),
      collaborationStyles: strList('collaboration_styles'),
      keywords: strList('keywords'),
    );
  }

  Map<String, dynamic> toJson() => {
    'strength_roles': strengthRoles,
    'interest_projects': interestProjects,
    'collaboration_styles': collaborationStyles,
    'keywords': keywords,
  };
}

class UserProfile {
  const UserProfile({
    required this.userId,
    required this.name,
    required this.email,
    required this.school,
    required this.department,
    required this.grade,
    required this.friendCode,
    required this.isReviewer,
    required this.consents,
    required this.schoolVerificationStatus,
    required this.keywords,
    required this.personalScore,
    required this.peerRating,
    this.bio,
    this.bioAnalysis,
    this.academicStatus,
    this.primaryRole,
    this.signupSource = 'LEGACY',
    this.onboardingStatus = 'COMPLETED',
    this.onboardingBioChecked = false,
    this.portfolioLinks = const [],
    this.scoreBreakdown,
  });

  final String userId;
  final String name;
  final String email;
  final String? school;
  final String? department;
  final int? grade;
  final String friendCode;
  final bool isReviewer;
  final List<ConsentRecord> consents;
  final String? schoolVerificationStatus;
  final List<String> keywords;
  final double personalScore;
  final double? peerRating;
  final String? bio;
  final BioAnalysis? bioAnalysis;
  final String? academicStatus;
  final String? primaryRole;
  final String signupSource;
  final String onboardingStatus;
  final bool onboardingBioChecked;
  final List<String> portfolioLinks;
  final ScoreBreakdown? scoreBreakdown;

  bool get needsFirstLoginOnboarding =>
      signupSource == 'SIGNUP' && onboardingStatus == 'PENDING';

  ConsentRecord? get latestAiAnalysisConsent {
    for (final c in consents) {
      if (c.key == 'ai-analysis-v1' || c.key.startsWith('ai-analysis-v1/')) {
        return c;
      }
    }
    return null;
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final rawConsents = json['consents'] as Map<String, dynamic>? ?? const {};
    final consents = <ConsentRecord>[];
    for (final entry in rawConsents.entries) {
      final val = entry.value;
      if (val is Map<String, dynamic>) {
        final ts = val['recorded_at']?.toString();
        consents.add(
          ConsentRecord(
            key: entry.key,
            accepted: val['accepted'] == true,
            recordedAt: ts != null ? DateTime.tryParse(ts) : null,
          ),
        );
      }
    }
    consents.sort((a, b) {
      final da = a.recordedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final db = b.recordedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return db.compareTo(da);
    });

    return UserProfile(
      userId: json['user_id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      school: json['school'] as String?,
      department: json['department'] as String?,
      grade: (json['grade'] as num?)?.toInt(),
      friendCode: json['friend_code'] as String,
      isReviewer: json['is_reviewer'] == true,
      consents: consents,
      schoolVerificationStatus: json['school_verification_status'] as String?,
      keywords: (json['keywords'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      personalScore: (json['personal_score'] as num?)?.toDouble() ?? 0.0,
      peerRating: (json['peer_rating'] as num?)?.toDouble(),
      bio: json['bio'] as String?,
      bioAnalysis: json['bio_analysis'] is Map<String, dynamic>
          ? BioAnalysis.fromJson(json['bio_analysis'] as Map<String, dynamic>)
          : null,
      academicStatus: json['academic_status'] as String?,
      primaryRole: json['primary_role'] as String?,
      signupSource: json['signup_source'] as String? ?? 'LEGACY',
      onboardingStatus: json['onboarding_status'] as String? ?? 'COMPLETED',
      onboardingBioChecked: json['onboarding_bio_checked'] == true,
      portfolioLinks: (json['portfolio_links'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      scoreBreakdown: json['score_breakdown'] is Map<String, dynamic>
          ? ScoreBreakdown.fromJson(
              json['score_breakdown'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}

class SchoolVerificationItem {
  const SchoolVerificationItem({
    required this.verificationId,
    required this.userId,
    required this.school,
    required this.status,
    required this.requestedAt,
    required this.reviewedAt,
    required this.reviewerId,
    required this.reviewNote,
  });

  final String verificationId;
  final String userId;
  final String school;
  final String status;
  final DateTime requestedAt;
  final DateTime? reviewedAt;
  final String? reviewerId;
  final String? reviewNote;

  factory SchoolVerificationItem.fromJson(Map<String, dynamic> json) {
    return SchoolVerificationItem(
      verificationId: json['verification_id'] as String,
      userId: json['user_id'] as String,
      school: json['school'] as String,
      status: json['status'] as String,
      requestedAt: DateTime.parse(json['requested_at'] as String),
      reviewedAt: json['reviewed_at'] != null
          ? DateTime.parse(json['reviewed_at'] as String)
          : null,
      reviewerId: json['reviewer_id'] as String?,
      reviewNote: json['review_note'] as String?,
    );
  }
}

class NormalizedProject {
  const NormalizedProject({
    required this.role,
    required this.contribution,
    required this.result,
    required this.keywords,
  });

  final String role;
  final String contribution;
  final String result;
  final List<String> keywords;

  factory NormalizedProject.fromJson(Map<String, dynamic> json) {
    return NormalizedProject(
      role: json['role']?.toString() ?? '',
      contribution: json['contribution']?.toString() ?? '',
      result: json['result']?.toString() ?? '',
      keywords: (json['keywords'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class PortfolioItem {
  const PortfolioItem({
    required this.itemId,
    required this.title,
    required this.rawText,
    required this.sourceFileRef,
    required this.normalizedText,
    required this.updatedAt,
  });

  final String itemId;
  final String title;
  final String rawText;
  final String? sourceFileRef;
  final NormalizedProject? normalizedText;
  final DateTime updatedAt;

  factory PortfolioItem.fromJson(Map<String, dynamic> json) {
    final norm = json['normalized_text'];
    return PortfolioItem(
      itemId: json['item_id'] as String,
      title: json['title'] as String,
      rawText: json['raw_text'] as String,
      sourceFileRef: json['source_file_ref'] as String?,
      normalizedText: norm is Map<String, dynamic>
          ? NormalizedProject.fromJson(norm)
          : null,
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}

class PublicUserProfile {
  const PublicUserProfile({
    required this.userId,
    required this.name,
    required this.friendCode,
  });

  final String userId;
  final String name;
  final String friendCode;

  factory PublicUserProfile.fromJson(Map<String, dynamic> json) {
    return PublicUserProfile(
      userId: json['user_id'] as String,
      name: json['name'] as String,
      friendCode: json['friend_code'] as String,
    );
  }
}

class FriendshipItem {
  const FriendshipItem({
    required this.userAId,
    required this.userBId,
    required this.requesterUserId,
    required this.status,
    required this.requestedAt,
    required this.updatedAt,
  });

  final String userAId;
  final String userBId;
  final String requesterUserId;
  final String status;
  final DateTime requestedAt;
  final DateTime updatedAt;

  String otherUserId(String myUserId) => userAId == myUserId ? userBId : userAId;

  bool isIncomingPending(String myUserId) =>
      status == 'PENDING' && requesterUserId != myUserId;

  bool isOutgoingPending(String myUserId) =>
      status == 'PENDING' && requesterUserId == myUserId;

  factory FriendshipItem.fromJson(Map<String, dynamic> json) {
    return FriendshipItem(
      userAId: json['user_a_id'] as String,
      userBId: json['user_b_id'] as String,
      requesterUserId: json['requester_user_id'] as String,
      status: json['status'] as String,
      requestedAt: DateTime.parse(json['requested_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}

class MatchInviteItem {
  const MatchInviteItem({
    required this.requestId,
    required this.inviteeUserId,
    required this.status,
    required this.invitedAt,
    required this.respondedAt,
  });

  final String requestId;
  final String inviteeUserId;
  final String status;
  final DateTime invitedAt;
  final DateTime? respondedAt;

  factory MatchInviteItem.fromJson(Map<String, dynamic> json) {
    return MatchInviteItem(
      requestId: json['request_id'] as String,
      inviteeUserId: json['invitee_user_id'] as String,
      status: json['status'] as String,
      invitedAt: DateTime.parse(json['invited_at'] as String),
      respondedAt: json['responded_at'] != null
          ? DateTime.parse(json['responded_at'] as String)
          : null,
    );
  }
}

class MatchRequestView {
  const MatchRequestView({
    required this.requestId,
    required this.requesterUserId,
    required this.regionFilter,
    required this.gradeFilter,
    required this.keywords,
    required this.minTeamSize,
    required this.maxTeamSize,
    required this.status,
    required this.requestedAt,
    required this.failureReason,
    required this.memberIds,
    required this.proposalId,
    this.departmentFilter,
    this.roleFilter,
    this.minPersonalScore,
    this.maxPersonalScore,
  });

  final String requestId;
  final String requesterUserId;
  final String regionFilter;
  final List<int> gradeFilter;
  final List<String> keywords;
  final int minTeamSize;
  final int maxTeamSize;
  final String status;
  final DateTime? requestedAt;
  final String? failureReason;
  final List<String> memberIds;
  final String? proposalId;
  final List<String>? departmentFilter;
  final List<String>? roleFilter;
  final int? minPersonalScore;
  final int? maxPersonalScore;

  bool get isActive => const {'DRAFT', 'QUEUED', 'PROCESSING', 'PROPOSED'}.contains(status);
  bool get isWaiting => const {'QUEUED', 'PROCESSING'}.contains(status);
  bool get isTerminal =>
      const {'CONFIRMED', 'CANCELLED', 'REJECTED', 'EXPIRED', 'FAILED'}.contains(status);

  bool isLeader(String myUserId) => requesterUserId == myUserId;

  factory MatchRequestView.fromJson(Map<String, dynamic> json) {
    return MatchRequestView(
      requestId: json['request_id'] as String,
      requesterUserId: json['requester_user_id'] as String,
      regionFilter: json['region_filter'] as String,
      gradeFilter: (json['grade_filter'] as List<dynamic>)
          .map((e) => (e as num).toInt())
          .toList(),
      keywords: (json['keywords'] as List<dynamic>)
          .map((e) => e.toString())
          .toList(),
      minTeamSize: (json['min_team_size'] as num).toInt(),
      maxTeamSize: (json['max_team_size'] as num).toInt(),
      status: json['status'] as String,
      requestedAt: json['requested_at'] != null
          ? DateTime.parse(json['requested_at'] as String)
          : null,
      failureReason: json['failure_reason'] as String?,
      memberIds: (json['member_ids'] as List<dynamic>)
          .map((e) => e.toString())
          .toList(),
      proposalId: json['proposal_id'] as String?,
      departmentFilter: (json['department_filter'] as List?)?.cast<String>(),
      roleFilter: (json['role_filter'] as List?)?.cast<String>(),
      minPersonalScore: json['min_personal_score'] as int?,
      maxPersonalScore: json['max_personal_score'] as int?,
    );
  }
}

class ProposalParticipant {
  const ProposalParticipant({
    required this.name,
    required this.department,
    required this.projects,
  });

  final String name;
  final String? department;
  final List<NormalizedProject> projects;

  factory ProposalParticipant.fromJson(Map<String, dynamic> json) {
    return ProposalParticipant(
      name: json['name'] as String,
      department: json['department'] as String?,
      projects: (json['projects'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(NormalizedProject.fromJson)
          .toList(),
    );
  }
}

class ProposalParty {
  const ProposalParty({
    required this.responseStatus,
    required this.respondedAt,
    required this.members,
  });

  final String responseStatus;
  final DateTime? respondedAt;
  final List<ProposalParticipant> members;

  factory ProposalParty.fromJson(Map<String, dynamic> json) {
    return ProposalParty(
      responseStatus: json['response_status'] as String,
      respondedAt: json['responded_at'] != null
          ? DateTime.parse(json['responded_at'] as String)
          : null,
      members: (json['members'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ProposalParticipant.fromJson)
          .toList(),
    );
  }
}

class MatchProposalView {
  const MatchProposalView({
    required this.proposalId,
    required this.status,
    required this.proposedAt,
    required this.expiresAt,
    required this.reason,
    required this.teamId,
    required this.myRequestId,
    required this.canRespond,
    required this.parties,
  });

  final String proposalId;
  final String status;
  final DateTime proposedAt;
  final DateTime expiresAt;
  final String reason;
  final String? teamId;
  final String myRequestId;
  final bool canRespond;
  final List<ProposalParty> parties;

  int get acceptedPartyCount =>
      parties.where((p) => p.responseStatus == 'ACCEPTED').length;
  int get totalPartyCount => parties.length;
  int get totalMemberCount =>
      parties.fold<int>(0, (sum, p) => sum + p.members.length);

  factory MatchProposalView.fromJson(Map<String, dynamic> json) {
    return MatchProposalView(
      proposalId: json['proposal_id'] as String,
      status: json['status'] as String,
      proposedAt: DateTime.parse(json['proposed_at'] as String),
      expiresAt: DateTime.parse(json['expires_at'] as String),
      reason: json['reason']?.toString() ?? '',
      teamId: json['team_id'] as String?,
      myRequestId: json['my_request_id'] as String,
      canRespond: json['can_respond'] == true,
      parties: (json['parties'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ProposalParty.fromJson)
          .toList(),
    );
  }
}

class TeamParticipant {
  const TeamParticipant({
    required this.userId,
    required this.name,
    required this.joinedAt,
  });

  final String userId;
  final String name;
  final DateTime joinedAt;

  factory TeamParticipant.fromJson(Map<String, dynamic> json) {
    return TeamParticipant(
      userId: json['user_id'] as String,
      name: json['name'] as String,
      joinedAt: DateTime.parse(json['joined_at'] as String),
    );
  }
}

class TeamView {
  const TeamView({
    required this.teamId,
    required this.proposalId,
    required this.keywords,
    required this.confirmedAt,
    required this.members,
    this.status = 'ACTIVE',
    this.capacity = 4,
    this.vacantRoles = const [],
    this.rematchStatus = 'NONE',
    this.completedAt,
    this.evaluationDeadline,
    this.disbandedAt,
    this.completeVoteCount = 0,
    this.disbandVoteCount = 0,
    this.requiredVoteCount = 2,
    this.myVotes = const [],
  });

  final String teamId;
  final String proposalId;
  final List<String> keywords;
  final DateTime confirmedAt;
  final List<TeamParticipant> members;
  final String status;
  final int capacity;
  final List<String> vacantRoles;
  final String rematchStatus;
  final DateTime? completedAt;
  final DateTime? evaluationDeadline;
  final DateTime? disbandedAt;
  final int completeVoteCount;
  final int disbandVoteCount;
  final int requiredVoteCount;
  final List<String> myVotes;

  factory TeamView.fromJson(Map<String, dynamic> json) {
    final members = (json['members'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TeamParticipant.fromJson)
        .toList();
    final defaultRequired = members.length <= 1
        ? (members.isEmpty ? 1 : members.length)
        : members.length == 2
        ? 2
        : (members.length + 1) ~/ 2;
    return TeamView(
      teamId: json['team_id'] as String,
      proposalId: json['proposal_id'] as String,
      keywords: (json['keywords'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      confirmedAt: DateTime.parse(json['confirmed_at'] as String),
      members: members,
      status: json['status'] as String? ?? 'ACTIVE',
      capacity: (json['capacity'] as num?)?.toInt() ?? 4,
      vacantRoles: (json['vacant_roles'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      rematchStatus: json['rematch_status'] as String? ?? 'NONE',
      completedAt: json['completed_at'] != null
          ? DateTime.parse(json['completed_at'] as String)
          : null,
      evaluationDeadline: json['evaluation_deadline'] != null
          ? DateTime.parse(json['evaluation_deadline'] as String)
          : null,
      disbandedAt: json['disbanded_at'] != null
          ? DateTime.parse(json['disbanded_at'] as String)
          : null,
      completeVoteCount: (json['complete_vote_count'] as num?)?.toInt() ?? 0,
      disbandVoteCount: (json['disband_vote_count'] as num?)?.toInt() ?? 0,
      requiredVoteCount:
          (json['required_vote_count'] as num?)?.toInt() ?? defaultRequired,
      myVotes: (json['my_votes'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class TeamDeliverable {
  const TeamDeliverable({
    required this.deliverableId,
    required this.teamId,
    required this.submittedBy,
    required this.submittedByName,
    required this.title,
    required this.submittedAt,
    this.description,
    this.fileName,
    this.fileMime,
    this.fileSize = 0,
  });

  final String deliverableId;
  final String teamId;
  final String submittedBy;
  final String submittedByName;
  final String title;
  final String? description;
  final String? fileName;
  final String? fileMime;
  final int fileSize;
  final DateTime submittedAt;

  factory TeamDeliverable.fromJson(Map<String, dynamic> json) {
    return TeamDeliverable(
      deliverableId: json['deliverable_id'] as String,
      teamId: json['team_id'] as String,
      submittedBy: json['submitted_by'] as String,
      submittedByName: json['submitted_by_name'] as String? ?? '팀원',
      title: json['title'] as String,
      description: json['description'] as String?,
      fileName: json['file_name'] as String?,
      fileMime: json['file_mime'] as String?,
      fileSize: (json['file_size'] as num?)?.toInt() ?? 0,
      submittedAt: DateTime.parse(json['submitted_at'] as String),
    );
  }
}

class EvaluationMemberStatus {
  const EvaluationMemberStatus({
    required this.userId,
    required this.name,
    required this.submitted,
  });

  final String userId;
  final String name;
  final bool submitted;

  factory EvaluationMemberStatus.fromJson(Map<String, dynamic> json) {
    return EvaluationMemberStatus(
      userId: json['user_id'] as String,
      name: json['name'] as String,
      submitted: json['submitted'] == true,
    );
  }
}

class EvaluationStatusView {
  const EvaluationStatusView({
    required this.teamId,
    required this.status,
    required this.members,
    this.deadline,
    this.daysRemaining,
    this.isClosed = false,
  });

  final String teamId;
  final String status;
  final DateTime? deadline;
  final int? daysRemaining;
  final bool isClosed;
  final List<EvaluationMemberStatus> members;

  factory EvaluationStatusView.fromJson(Map<String, dynamic> json) {
    return EvaluationStatusView(
      teamId: json['team_id'] as String,
      status: json['status'] as String,
      deadline: json['deadline'] != null
          ? DateTime.parse(json['deadline'] as String)
          : null,
      daysRemaining: (json['days_remaining'] as num?)?.toInt(),
      isClosed: json['is_closed'] == true,
      members: (json['members'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(EvaluationMemberStatus.fromJson)
          .toList(),
    );
  }
}

class JoinApplicantView {
  const JoinApplicantView({
    required this.userId,
    required this.name,
    this.primaryRole,
    this.school,
    this.grade,
    this.department,
    this.peerRating,
  });

  final String userId;
  final String name;
  final String? primaryRole;
  final String? school;
  final int? grade;
  final String? department;
  final double? peerRating;

  factory JoinApplicantView.fromJson(Map<String, dynamic> json) {
    return JoinApplicantView(
      userId: json['user_id'] as String,
      name: json['name'] as String,
      primaryRole: json['primary_role'] as String?,
      school: json['school'] as String?,
      grade: (json['grade'] as num?)?.toInt(),
      department: json['department'] as String?,
      peerRating: (json['peer_rating'] as num?)?.toDouble(),
    );
  }
}

class JoinApprovalView {
  const JoinApprovalView({
    required this.userId,
    required this.name,
    required this.status,
    this.respondedAt,
  });

  final String userId;
  final String name;
  final String status;
  final DateTime? respondedAt;

  factory JoinApprovalView.fromJson(Map<String, dynamic> json) {
    return JoinApprovalView(
      userId: json['user_id'] as String,
      name: json['name'] as String,
      status: json['status'] as String,
      respondedAt: json['responded_at'] != null
          ? DateTime.parse(json['responded_at'] as String)
          : null,
    );
  }
}

class TeamJoinRequestView {
  const TeamJoinRequestView({
    required this.requestId,
    required this.teamId,
    required this.applicant,
    required this.approvals,
    required this.status,
    required this.createdAt,
    this.decidedAt,
  });

  final String requestId;
  final String teamId;
  final JoinApplicantView applicant;
  final List<JoinApprovalView> approvals;
  final String status;
  final DateTime createdAt;
  final DateTime? decidedAt;

  factory TeamJoinRequestView.fromJson(Map<String, dynamic> json) {
    return TeamJoinRequestView(
      requestId: json['request_id'] as String,
      teamId: json['team_id'] as String,
      applicant: JoinApplicantView.fromJson(
        json['applicant'] as Map<String, dynamic>,
      ),
      approvals: (json['approvals'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(JoinApprovalView.fromJson)
          .toList(),
      status: json['status'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      decidedAt: json['decided_at'] != null
          ? DateTime.parse(json['decided_at'] as String)
          : null,
    );
  }
}

class TeamInviteView {
  const TeamInviteView({
    required this.inviteId,
    required this.teamId,
    required this.teamKeywords,
    required this.inviterUserId,
    required this.inviterName,
    required this.memberCount,
    required this.capacity,
    required this.vacantRoles,
    required this.status,
    required this.createdAt,
    this.respondedAt,
  });

  final String inviteId;
  final String teamId;
  final List<String> teamKeywords;
  final String inviterUserId;
  final String inviterName;
  final int memberCount;
  final int capacity;
  final List<String> vacantRoles;
  final String status;
  final DateTime createdAt;
  final DateTime? respondedAt;

  factory TeamInviteView.fromJson(Map<String, dynamic> json) {
    return TeamInviteView(
      inviteId: json['invite_id'] as String,
      teamId: json['team_id'] as String,
      teamKeywords: (json['team_keywords'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      inviterUserId: json['inviter_user_id'] as String,
      inviterName: json['inviter_name'] as String? ?? '팀원',
      memberCount: (json['member_count'] as num?)?.toInt() ?? 0,
      capacity: (json['capacity'] as num?)?.toInt() ?? 4,
      vacantRoles: (json['vacant_roles'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      status: json['status'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      respondedAt: json['responded_at'] != null
          ? DateTime.parse(json['responded_at'] as String)
          : null,
    );
  }
}

class TeamInviteResponseView {
  const TeamInviteResponseView({
    required this.inviteId,
    required this.status,
    this.joinRequestId,
  });

  final String inviteId;
  final String status;
  final String? joinRequestId;

  factory TeamInviteResponseView.fromJson(Map<String, dynamic> json) {
    return TeamInviteResponseView(
      inviteId: json['invite_id'] as String,
      status: json['status'] as String,
      joinRequestId: json['join_request_id'] as String?,
    );
  }
}

class TeamRecruitmentView {
  const TeamRecruitmentView({
    required this.recruitmentId,
    required this.teamId,
    required this.method,
    required this.roles,
    required this.status,
    required this.createdAt,
  });

  final String recruitmentId;
  final String teamId;
  final String method;
  final List<String> roles;
  final String status;
  final DateTime createdAt;

  factory TeamRecruitmentView.fromJson(Map<String, dynamic> json) {
    return TeamRecruitmentView(
      recruitmentId: json['recruitment_id'] as String,
      teamId: json['team_id'] as String,
      method: json['method'] as String,
      roles: (json['roles'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      status: json['status'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class Certification {
  Certification.fromJson(Map<String, dynamic> json)
    : certificationId = json['certification_id'] as String,
      userId = json['user_id'] as String,
      name = json['name'] as String,
      category = json['category'] as String,
      difficultyScore = (json['difficulty_score'] as num).toDouble(),
      acquiredAt = json['acquired_at'] as String?,
      createdAt = DateTime.parse(json['created_at'] as String);

  final String certificationId;
  final String userId;
  final String name;
  final String category;
  final double difficultyScore;
  final String? acquiredAt;
  final DateTime createdAt;
}

class TeamRating {
  TeamRating.fromJson(Map<String, dynamic> json)
    : ratingId = json['rating_id'] as String,
      teamId = json['team_id'] as String,
      raterUserId = json['rater_user_id'] as String,
      rateeUserId = json['ratee_user_id'] as String,
      score = json['score'] as int,
      comment = json['comment'] as String?,
      createdAt = DateTime.parse(json['created_at'] as String);

  final String ratingId;
  final String teamId;
  final String raterUserId;
  final String rateeUserId;
  final int score;
  final String? comment;
  final DateTime createdAt;
}

class ChatMessage {
  ChatMessage.fromJson(Map<String, dynamic> json)
    : messageId = json['message_id'] as String,
      senderUserId = json['sender_user_id'] as String,
      senderName = json['sender_name'] as String,
      content = json['content'] as String,
      cursor = json['created_at'] as String,
      createdAt = DateTime.parse(json['created_at'] as String);

  final String messageId;
  final String senderUserId;
  final String senderName;
  final String content;
  final DateTime createdAt;

  // Keep the server timestamp intact for the exclusive after query on Flutter Web.
  final String cursor;
}

class TeamReport {
  TeamReport.fromJson(Map<String, dynamic> json)
    : reportId = json['report_id'] as String,
      teamId = json['team_id'] as String,
      reporterUserId = json['reporter_user_id'] as String,
      reportedUserId = json['reported_user_id'] as String,
      reason = json['reason'] as String,
      keywords = (json['keywords'] as List).cast<String>(),
      description = json['description'] as String,
      status = json['status'] as String,
      createdAt = DateTime.parse(json['created_at'] as String);

  final String reportId;
  final String teamId;
  final String reporterUserId;
  final String reportedUserId;
  final String reason;
  final List<String> keywords;
  final String description;
  final String status;
  final DateTime createdAt;
}

class AppNotificationItem {
  const AppNotificationItem({
    required this.notificationId,
    required this.proposalId,
    required this.teamId,
    required this.kind,
    required this.createdAt,
  });

  final String notificationId;
  final String proposalId;
  final String? teamId;
  final String kind;
  final DateTime createdAt;

  factory AppNotificationItem.fromJson(Map<String, dynamic> json) {
    return AppNotificationItem(
      notificationId: json['notification_id'] as String,
      proposalId: json['proposal_id'] as String,
      teamId: json['team_id'] as String?,
      kind: json['kind'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
